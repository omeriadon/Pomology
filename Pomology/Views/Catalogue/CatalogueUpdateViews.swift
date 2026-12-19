import Defaults
import SwiftUI

// MARK: Host

extension View {
	/// The download chooser, which opens whenever nothing is chosen, and the banner for downloads someone asked for and for failures.
	func catalogueDownloads() -> some View {
		modifier(CatalogueDownloadsHost())
	}
}

private struct CatalogueDownloadsHost: ViewModifier {
	@Bindable private var store = CatalogueStore.shared

	func body(content: Content) -> some View {
		content
			.overlay(alignment: .top) {
				CatalogueUpdateBanner()
			}
		#if os(iOS)
			.background {
				WindowSheet(isPresented: $store.showsChooser) {
					CatalogueChooser()
				}
			}
		#else
			.sheet(isPresented: $store.showsChooser) {
				CatalogueChooser()
			}
		#endif
	}
}

#if os(iOS)
	/// Presents a sheet in its own window above the floating tab bar (`windowLevel = .normal + 1`),
	/// so the tab bar never covers it.
	private struct WindowSheet<SheetContent: View>: UIViewRepresentable {
		@Binding var isPresented: Bool
		@ViewBuilder let content: () -> SheetContent

		func makeCoordinator() -> Coordinator {
			Coordinator(isPresented: $isPresented)
		}

		func makeUIView(context: Context) -> WindowAnchorView {
			let view = WindowAnchorView()
			view.onWindowChange = { [weak coordinator = context.coordinator] window in
				coordinator?.hostWindow = window
				coordinator?.sync()
			}
			return view
		}

		func updateUIView(_ uiView: WindowAnchorView, context: Context) {
			context.coordinator.isPresented = $isPresented
			context.coordinator.hostWindow = uiView.window
			context.coordinator.wantsPresentation = isPresented
			context.coordinator.makeContent = { AnyView(content().windowStyle()) }
			context.coordinator.sync()
		}

		static func dismantleUIView(_: WindowAnchorView, coordinator: Coordinator) {
			coordinator.tearDown()
		}

		final class WindowAnchorView: UIView {
			var onWindowChange: ((UIWindow?) -> Void)?

			override func didMoveToWindow() {
				super.didMoveToWindow()
				onWindowChange?(window)
			}
		}

		@MainActor
		final class Coordinator: NSObject, UIAdaptivePresentationControllerDelegate {
			var isPresented: Binding<Bool>
			weak var hostWindow: UIWindow?
			var wantsPresentation = false
			var makeContent: (() -> AnyView)?
			private var sheetWindow: UIWindow?
			private var presentedHost: UIHostingController<AnyView>?

			init(isPresented: Binding<Bool>) {
				self.isPresented = isPresented
			}

			func sync() {
				if wantsPresentation {
					guard let wrapped = makeContent?() else { return }
					if let presentedHost {
						presentedHost.rootView = wrapped
						return
					}
					guard let scene = hostWindow?.windowScene else { return }
					let window = UIWindow(windowScene: scene)
					window.windowLevel = .normal + 2
					window.backgroundColor = .clear
					let root = UIViewController()
					root.view.backgroundColor = .clear
					window.rootViewController = root
					window.makeKeyAndVisible()

					let host = UIHostingController(rootView: wrapped)
					host.isModalInPresentation = true
					host.presentationController?.delegate = self
					sheetWindow = window
					presentedHost = host

					Task { @MainActor [weak self, weak root, weak host] in
						guard let self, let root, let host, presentedHost === host else { return }
						root.present(host, animated: true)
					}
				} else {
					dismiss()
				}
			}

			func presentationControllerDidDismiss(_: UIPresentationController) {
				cleanUpWindow()
				isPresented.wrappedValue = false
			}

			func dismiss() {
				guard let window = sheetWindow, let root = window.rootViewController else {
					cleanUpWindow()
					return
				}
				presentedHost = nil
				if root.presentedViewController != nil {
					root.dismiss(animated: true) { [weak self] in
						self?.cleanUpWindow()
					}
				} else {
					cleanUpWindow()
				}
			}

			func tearDown() {
				cleanUpWindow()
			}

			private func cleanUpWindow() {
				presentedHost = nil
				sheetWindow?.isHidden = true
				sheetWindow = nil
			}
		}
	}
#endif

// MARK: Banner

/// Floats over the top of the window while a download someone asked for runs, then says it's done.
/// It also says when an update failed for a reason other than being offline. A tap opens Downloads, which grows out of the banner.
struct CatalogueUpdateBanner: View {
	@Namespace private var namespace
	@State private var showsDetails = false
	@Default(.haptics) private var haptics
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	private var store: CatalogueStore { .shared }

	var body: some View {
		ZStack {
			if store.showsBanner {
				Button {
					showsDetails = true
				} label: {
					CatalogueBannerContent(phase: store.phase)
				}
				.buttonStyle(.plain)
				.catalogueZoomSource("catalogue-banner", in: namespace)
				.accessibilityElement(children: .combine)
				.accessibilityHint("Shows your downloads")
				.transition(
					reduceMotion
						? .opacity
						: .move(edge: .top).combined(with: AnyTransition(.blurOpacity)).combined(with: .scale(scale: 0.85, anchor: .top))
				)
			}
		}
		.animation(.spring(duration: 0.55, bounce: 0.32), value: store.showsBanner)
		.padding(.top, 6)
		.sensoryFeedback(.success, trigger: store.phase) { _, new in
			guard haptics, store.showsBanner else { return false }
			return new.isFinished
		}
		.sheet(isPresented: $showsDetails) {
			CatalogueDownloadsSheet()
				.catalogueZoom("catalogue-banner", in: namespace)
		}
	}
}

/// The glass capsule itself: the ring, what's happening, and how far it's got.
private struct CatalogueBannerContent: View {
	let phase: CatalogueStore.Phase
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	var body: some View {
		HStack(spacing: 12) {
			CatalogueProgressRing(phase: phase, lineWidth: 3.5)
				.font(.system(size: 12, weight: .bold))
				.frame(width: 32, height: 32)

			VStack(alignment: .leading, spacing: 1) {
				Text(phase.title)
					.font(.subheadline.weight(.semibold))
					.contentTransition(.interpolate)
				Text(phase.detail)
					.font(.caption)
					.foregroundStyle(.secondary)
					.lineLimit(2)
					.monospacedDigit()
					.contentTransition(.numericText(value: phase.fraction ?? 0))
			}
			.frame(maxWidth: .infinity, alignment: .leading)

			if let fraction = phase.fraction, phase.isBusy {
				Text(fraction, format: .percent.precision(.fractionLength(0)))
					.font(.caption.weight(.semibold))
					.monospacedDigit()
					.foregroundStyle(.tint)
					.contentTransition(.numericText(value: fraction))
			} else {
				Image(systemName: "chevron.right")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.tertiary)
					.accessibilityHidden(true)
			}
		}
		.animation(.smooth, value: phase)
		.padding(.leading, 8)
		.padding(.trailing, 16)
		.padding(.vertical, 8)
		.frame(maxWidth: 440)
		.background {
			if phase.isBusy, !reduceMotion {
				CatalogueShimmer()
					.clipShape(.capsule)
			}
		}
		.glassEffect(.regular.tint(phase.tint.opacity(0.22)).interactive(), in: .capsule)
		.shadow(color: phase.tint.opacity(0.25), radius: 18, y: 6)
		.padding(.horizontal, 16)
		.tint(phase.tint)
	}
}

/// A soft band of light that sweeps across while something downloads.
struct CatalogueShimmer: View {
	var body: some View {
		TimelineView(.animation) { context in
			let cycle = 2.2
			let progress = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: cycle) / cycle
			GeometryReader { proxy in
				LinearGradient(
					colors: [.clear, .white.opacity(0.22), .clear],
					startPoint: .leading,
					endPoint: .trailing
				)
				.frame(width: proxy.size.width * 0.45)
				.offset(x: (proxy.size.width * 1.45) * progress - proxy.size.width * 0.45)
				.blendMode(.plusLighter)
			}
		}
		.allowsHitTesting(false)
		.accessibilityHidden(true)
	}
}

// MARK: Ring

/// Shows how a download is going: it spins while there's no measure yet, fills as it goes, and turns into a tick when done.
struct CatalogueProgressRing: View {
	let phase: CatalogueStore.Phase
	var lineWidth: CGFloat = 3.5
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	var body: some View {
		ZStack {
			Circle()
				.stroke(.tint.opacity(0.18), lineWidth: lineWidth)

			if let fraction = phase.ringFraction {
				Circle()
					.trim(from: 0, to: fraction)
					.stroke(gradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
					.rotationEffect(.degrees(-90))
					.animation(.smooth(duration: 0.4), value: fraction)
			} else {
				TimelineView(.animation(paused: reduceMotion)) { context in
					let cycle = 1.1
					let turn = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: cycle) / cycle
					Circle()
						.trim(from: 0, to: 0.32)
						.stroke(gradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
						.rotationEffect(.degrees(turn * 360))
				}
			}

			Image(systemName: phase.symbol)
				.foregroundStyle(.tint)
				.contentTransition(.symbolEffect(.replace))
				.symbolEffect(.bounce, value: phase.isFinished)
		}
		.accessibilityHidden(true)
	}

	private var gradient: AngularGradient {
		AngularGradient(
			colors: [phase.tint.opacity(0.55), phase.tint, phase.tint.mix(with: .white, by: 0.35), phase.tint.opacity(0.55)],
			center: .center
		)
	}
}

// MARK: Wording

extension CatalogueStore.Phase {
	var isBusy: Bool {
		switch self {
			case .checking, .working: true
			default: false
		}
	}

	var isFinished: Bool {
		if case .finished = self { true } else { false }
	}

	/// How far the work has got, when that's known.
	var fraction: Double? {
		if case let .working(progress) = self, progress.total > 0 {
			return progress.fraction
		}
		return nil
	}

	/// How full the ring is. Nil spins it.
	var ringFraction: Double? {
		switch self {
			case .idle, .finished, .failed, .needsNewerApp: 1
			case let .working(progress): progress.total == 0 || progress.stage == .checking ? nil : progress.fraction
			case .checking: nil
		}
	}

	var symbol: String {
		switch self {
			case .idle: "checkmark"
			case .checking: "magnifyingglass"
			case let .working(progress):
				switch progress.stage {
					case .downloading: "arrow.down"
					case .extracting: "shippingbox"
					case .checking: "checkmark.shield"
					case .photos: "photo"
				}
			case let .finished(changes): changes.newDevices.isEmpty ? "checkmark" : "sparkles"
			case .failed: "exclamationmark"
			case .needsNewerApp: "arrow.up"
		}
	}

	var tint: Color {
		switch self {
			case .failed: .orange
			case .needsNewerApp: .indigo
			default: .appAccent
		}
	}

	var title: String {
		switch self {
			case .idle, .checking: "Checking for updates"
			case let .working(progress):
				switch progress.stage {
					case .downloading: "Downloading"
					case .extracting: "Extracting"
					case .checking: "Checking the new data"
					case .photos: "Saving photos offline"
				}
			case .finished: "Download complete"
			case .failed: "Couldn't update the catalogue"
			case .needsNewerApp: "Update Pomology"
		}
	}

	var detail: String {
		switch self {
			case .idle, .checking:
				"Asking what's new"
			case let .working(progress):
				switch progress.unit {
					case .files:
						"\(progress.completed) of \(progress.total) files"
					case .bytes:
						"\(Int64(progress.completed).formatted(.byteCount(style: .file))) of \(Int64(progress.total).formatted(.byteCount(style: .file)))"
				}
			case let .finished(changes):
				changes.summary
			case let .failed(message):
				message
			case .needsNewerApp:
				"New data needs the latest version of the app"
		}
	}
}

extension CatalogueFiles.State.Changes {
	var addedCount: Int { added.values.reduce(0, +) }
	var changedCount: Int { changed.values.reduce(0, +) }
	var removedCount: Int { removed.values.reduce(0, +) }

	/// One line on what a download brought, leading with new devices.
	var summary: String {
		if isEmpty {
			return "Everything you chose is on this device"
		}
		switch newDevices.count {
			case 0:
				let count = addedCount + changedCount + removedCount
				return "\(count) \(count == 1 ? "file" : "files") updated"
			case 1:
				return "\(newDevices[0]) is new"
			default:
				return "\(newDevices.count) new devices"
		}
	}
}

// MARK: Zoom

extension View {
	/// Where a catalogue sheet grows from. Only iOS zooms sheets, so other platforms present them as usual.
	func catalogueZoomSource(_ id: String, in namespace: Namespace.ID) -> some View {
		#if os(iOS)
			matchedTransitionSource(id: id, in: namespace)
		#else
			self
		#endif
	}

	/// Zooms a catalogue sheet out of its source.
	func catalogueZoom(_ id: String, in namespace: Namespace.ID) -> some View {
		#if os(iOS)
			navigationTransition(.zoom(sourceID: id, in: namespace))
		#else
			self
		#endif
	}
}
