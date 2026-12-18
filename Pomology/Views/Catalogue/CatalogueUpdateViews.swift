import Defaults
import SwiftUI

// MARK: Banner

/// Floats over the top of the window while the catalogue updates from GitHub, then says what changed.
/// A tap opens the catalogue sheet, which grows out of the banner.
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
				.accessibilityHint("Shows the catalogue's details")
				.transition(
					reduceMotion
						? .opacity
						: .move(edge: .top).combined(with: .blurOpacity).combined(with: .scale(scale: 0.85, anchor: .top))
				)
			}
		}
		.animation(.spring(duration: 0.55, bounce: 0.32), value: store.showsBanner)
		.padding(.top, 6)
		.sensoryFeedback(.success, trigger: store.phase) { _, new in
			guard haptics, case let .finished(changes) = new else { return false }
			return !changes.isEmpty
		}
		.sheet(isPresented: $showsDetails) {
			CatalogueDataSheet()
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

/// A soft band of light that sweeps across the banner while it downloads.
private struct CatalogueShimmer: View {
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

/// Shows how an update is going: it spins while asking, fills while downloading, and turns into a tick when done.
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

// MARK: Sheet

/// Where the catalogue's data comes from, what the last update brought, and the photos kept on this device.
struct CatalogueDataSheet: View {
	@Environment(\.dismiss) private var dismiss
	@State private var confirmsClearing = false
	#if DEBUG
		@State private var usesRemoteData = CatalogueFiles.usesRemoteData
	#endif

	private var store: CatalogueStore { .shared }

	var body: some View {
		NavigationStack {
			List {
				Section {
					CatalogueHero()
				}
				.listRowBackground(Color.clear)

				if let changes = store.state?.changes, !changes.isEmpty {
					lastUpdate(changes)
				}

				storage
				source

				#if DEBUG
					developer
				#endif
			}
			.scrollContentBackground(.hidden)
			.navigationTitle("Catalogue")
			.toolbarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button(role: .cancel) { dismiss() } label: {
						Image(systemName: "xmark")
					}
					.accessibilityLabel("Close")
				}
			}
		}
		.presentationDetents([.fraction(0.65), .large])
		.onAppear { store.updatePhotoBytes() }
		#if os(macOS)
			.frame(minWidth: 440, minHeight: 560)
		#endif
	}

	private func lastUpdate(_ changes: CatalogueFiles.State.Changes) -> some View {
		Section {
			ForEach(changes.newDevices, id: \.self) { name in
				Label(name, systemImage: "sparkles")
					.symbolRenderingMode(.multicolor)
					.accessibilityLabel("New: \(name)")
			}
			if changes.addedCount > 0 {
				CatalogueCountRow(title: "Added", symbol: "plus.circle", count: changes.addedCount)
			}
			if changes.changedCount > 0 {
				CatalogueCountRow(title: "Changed", symbol: "pencil.circle", count: changes.changedCount)
			}
			if changes.removedCount > 0 {
				CatalogueCountRow(title: "Removed", symbol: "minus.circle", count: changes.removedCount)
			}
			LabeledContent {
				Text(Int64(changes.bytes), format: .byteCount(style: .file))
			} label: {
				Label("Downloaded", systemImage: "arrow.down.circle")
			}
		} header: {
			Text("Last Update")
		} footer: {
			if let updated = store.lastUpdated {
				Text("Updated \(updated.formatted(.relative(presentation: .named))).")
			}
		}
	}

	private var storage: some View {
		Section {
			LabeledContent {
				Text(store.photoBytes, format: .byteCount(style: .file))
					.contentTransition(.numericText(value: Double(store.photoBytes)))
					.animation(.smooth, value: store.photoBytes)
			} label: {
				Label("Downloaded Photos", systemImage: "photo.stack")
			}
			Button(role: .destructive) {
				confirmsClearing = true
			} label: {
				Label("Clear Downloaded Photos", systemImage: "trash")
			}
			.disabled(store.photoBytes == 0)
			.accessibilityHint("Frees space. Photos download again when you next look at them.")
			.confirmationDialog("Clear downloaded photos?", isPresented: $confirmsClearing) {
				Button("Clear Downloaded Photos", systemImage: "trash", role: .destructive) {
					store.clearPhotos()
				}
			} message: {
				Text("They download again when you next look at them.")
			}
		} header: {
			Text("Storage")
		} footer: {
			Text("Photos download as you look at them and stay on this device until it needs the space.")
		}
	}

	private var source: some View {
		Section {
			LabeledContent {
				Text(store.commit ?? "Built into the app")
					.monospaced()
			} label: {
				Label("Data From", systemImage: "arrow.triangle.branch")
			}
			LabeledContent {
				if let checked = store.lastChecked {
					Text(checked.formatted(.relative(presentation: .named)))
				} else {
					Text("Not yet")
				}
			} label: {
				Label("Last Checked", systemImage: "clock")
			}
		} footer: {
			Text("Pomology keeps its devices, events and software current from GitHub, and only downloads the files that changed.")
		}
	}

	#if DEBUG
		private var developer: some View {
			Section {
				Toggle(isOn: $usesRemoteData) {
					Label("Use Downloaded Data", systemImage: "hammer")
				}
				.onChange(of: usesRemoteData) { _, new in
					store.setUsesRemoteData(new)
				}
			} header: {
				Text("Debug Builds")
			} footer: {
				Text("Off, debug builds show the data in this build, so your edits aren't replaced by GitHub's copy.")
			}
		}
	#endif
}

/// The big ring at the top of the sheet, with what's going on and a button to check now.
private struct CatalogueHero: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	private var store: CatalogueStore { .shared }

	/// When nothing is running, the sheet still says how things stand.
	private var phase: CatalogueStore.Phase {
		switch store.phase {
			case .idle:
				if store.needsNewerApp {
					.needsNewerApp
				} else if let error = store.lastError {
					.failed(error)
				} else {
					.finished(CatalogueFiles.State.Changes())
				}
			case .checking:
				.checking
			default:
				store.phase
		}
	}

	var body: some View {
		VStack(spacing: 14) {
			ZStack {
				Circle()
					.fill(RadialGradient(colors: [phase.tint.opacity(0.4), .clear], center: .center, startRadius: 0, endRadius: 80))
					.frame(width: 170, height: 170)
					.blur(radius: 12)
					.phaseAnimator([false, true], trigger: phase.isBusy) { glow, pulsing in
						glow.scaleEffect(pulsing && phase.isBusy && !reduceMotion ? 1.12 : 1)
					} animation: { _ in
						.easeInOut(duration: 1.4)
					}

				CatalogueProgressRing(phase: phase, lineWidth: 6)
					.font(.system(size: 30, weight: .bold))
					.frame(width: 84, height: 84)
			}
			.frame(height: 110)

			VStack(spacing: 4) {
				Text(heroTitle)
					.font(.title3.weight(.semibold))
					.contentTransition(.interpolate)
				Text(heroDetail)
					.font(.callout)
					.foregroundStyle(.secondary)
					.multilineTextAlignment(.center)
					.monospacedDigit()
					.contentTransition(.numericText(value: phase.fraction ?? 0))
			}
			.accessibilityElement(children: .combine)

			Button {
				store.refresh(requested: true)
			} label: {
				Label(store.isBusy ? "Checking" : "Check for Updates", systemImage: "arrow.clockwise")
					.symbolEffect(.rotate, options: .repeat(.continuous), isActive: store.isBusy && !reduceMotion)
					.contentTransition(.interpolate)
			}
			.buttonStyle(.glassProminent)
			.disabled(store.isBusy)
			.accessibilityLabel("Check for updates")
		}
		.frame(maxWidth: .infinity)
		.padding(.vertical, 8)
		.tint(phase.tint)
		.animation(.smooth, value: phase)
	}

	private var heroTitle: String {
		if case .finished = phase, store.phase == .idle {
			return store.lastChecked == nil ? "Built-in data" : "Up to date"
		}
		return phase.title
	}

	private var heroDetail: String {
		if case .finished = phase, store.phase == .idle {
			guard let checked = store.lastChecked else {
				return "Pomology hasn't checked GitHub yet."
			}
			return "Checked \(checked.formatted(.relative(presentation: .named)))."
		}
		return phase.detail
	}
}

private struct CatalogueCountRow: View {
	let title: String
	let symbol: String
	let count: Int

	var body: some View {
		LabeledContent {
			Text("\(count) \(count == 1 ? "file" : "files")")
				.monospacedDigit()
		} label: {
			Label(title, systemImage: symbol)
		}
	}
}

// MARK: Settings

/// The catalogue's row in Settings, which opens the same sheet as the banner.
struct CatalogueSettingsSection: View {
	@Namespace private var namespace
	@State private var showsCatalogue = false

	private var store: CatalogueStore { .shared }

	var body: some View {
		Section("Catalogue") {
			Button {
				showsCatalogue = true
			} label: {
				HStack(spacing: 12) {
					CatalogueProgressRing(phase: store.isBusy ? store.phase : .finished(CatalogueFiles.State.Changes()), lineWidth: 2.5)
						.font(.system(size: 10, weight: .bold))
						.frame(width: 26, height: 26)
					VStack(alignment: .leading, spacing: 1) {
						Text("Catalogue Data")
						Text(status)
							.font(.caption)
							.foregroundStyle(.secondary)
					}
					Spacer(minLength: 8)
					Image(systemName: "chevron.right")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.tertiary)
						.accessibilityHidden(true)
				}
				.contentShape(.rect)
			}
			.buttonStyle(.plain)
			.catalogueZoomSource("catalogue-settings", in: namespace)
			.accessibilityElement(children: .combine)
			.accessibilityHint("Shows where the data comes from and the photos kept on this device")
		}
		.sheet(isPresented: $showsCatalogue) {
			CatalogueDataSheet()
				.catalogueZoom("catalogue-settings", in: namespace)
		}
		.onAppear { store.updatePhotoBytes() }
	}

	private var status: String {
		if store.isBusy {
			return store.phase.title
		}
		if store.needsNewerApp {
			return "New data needs the latest version"
		}
		guard let checked = store.lastChecked else {
			return "Built into the app"
		}
		return "Checked \(checked.formatted(.relative(presentation: .named)))"
	}
}

// MARK: Wording

extension CatalogueStore.Phase {
	var isBusy: Bool {
		switch self {
			case .checking, .downloading, .applying: true
			default: false
		}
	}

	var isFinished: Bool {
		if case .finished = self { true } else { false }
	}

	/// How far a download has got, when that's known.
	var fraction: Double? {
		switch self {
			case let .downloading(progress): progress.fraction
			case .applying: 1
			default: nil
		}
	}

	/// How full the ring is. Nil spins it.
	var ringFraction: Double? {
		switch self {
			case .idle, .finished, .failed, .needsNewerApp: 1
			case let .downloading(progress): progress.total == 0 ? nil : progress.fraction
			case .checking, .applying: nil
		}
	}

	var symbol: String {
		switch self {
			case .idle: "checkmark"
			case .checking: "magnifyingglass"
			case .downloading: "arrow.down"
			case .applying: "square.stack.3d.up"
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
			case .downloading, .applying: "Updating catalogue"
			case let .finished(changes): changes.isEmpty ? "Catalogue up to date" : "Catalogue updated"
			case .failed: "Couldn't update"
			case .needsNewerApp: "Update Pomology"
		}
	}

	var detail: String {
		switch self {
			case .idle, .checking:
				"Asking GitHub what's new"
			case let .downloading(progress):
				switch progress.unit {
					case .files:
						"\(progress.completed) of \(progress.total) files"
					case .bytes:
						"\(Int64(progress.completed).formatted(.byteCount(style: .file))) of \(Int64(progress.total).formatted(.byteCount(style: .file)))"
				}
			case .applying:
				"Checking the new data"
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

	/// One line on what an update brought, leading with new devices.
	var summary: String {
		if isEmpty {
			return "You have the latest data"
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
