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
			.sheet(isPresented: $store.showsChooser) {
				CatalogueChooser()
					.catalogueSheetStyle()
			}
			.sheet(isPresented: $store.showsDownloads) {
				CatalogueDownloadsSheet()
					.catalogueSheetStyle()
			}
	}
}

private extension View {
	/// These open from outside the window's own style, so on iPhone and iPad they bring it with them.
	func catalogueSheetStyle() -> some View {
		#if os(iOS)
			windowStyle().hidesTabBar()
		#else
			self
		#endif
	}
}

// MARK: Progress

/// The progress of a download, for the bottom of the Downloads sheet. It slides up into place while something downloads and back down when it's done.
struct CatalogueProgressInset: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	private var store: CatalogueStore { .shared }

	var body: some View {
		ZStack {
			if store.isDownloading {
				CatalogueBannerContent(phase: store.phase, onCancel: { store.cancelDownload() })
					.padding(.vertical, 6)
					.transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
			}
		}
		.frame(maxWidth: .infinity)
		.animation(.spring(duration: 0.55, bounce: 0.32), value: store.isDownloading)
	}
}

// MARK: Banner

/// Floats over the top of the window once a download someone asked for is done, or when an update failed for a reason other than being offline.
/// It also says when an update failed for a reason other than being offline. A tap opens Downloads, which grows out of the banner.
struct CatalogueUpdateBanner: View {
	@Default(.haptics) private var haptics
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	private var store: CatalogueStore { .shared }

	var body: some View {
		ZStack {
			if store.showsBanner {
				Button {
					store.showsDownloads = true
				} label: {
					CatalogueBannerContent(phase: store.phase)
				}
				.buttonStyle(.plain)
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
		.sensoryFeedback(.success, trigger: store.phase.isFinished) { _, isFinished in
			haptics && store.showsBanner && isFinished
		}
	}
}

/// The glass capsule itself: the ring, what's happening, and how far it's got.
private struct CatalogueBannerContent: View {
	let phase: CatalogueStore.Phase
	/// Shown while something downloads, so it can be stopped.
	var onCancel: (() -> Void)?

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

			if let onCancel, phase.isBusy {
				Button(role: .cancel) {
					onCancel()
				} label: {
					Image(systemName: "xmark")
						.font(.caption.weight(.bold))
				}
				.buttonStyle(.glass)
				.buttonBorderShape(.circle)
				.controlSize(.small)
				.accessibilityLabel("Cancel download")
			}
		}
		.animation(.smooth, value: phase)
		.padding(.leading, 8)
		.padding(.trailing, 16)
		.padding(.vertical, 8)
		.frame(maxWidth: 440)
		.glassEffect(.regular.tint(phase.tint.opacity(0.22)).interactive(), in: .capsule)
		.shadow(color: phase.tint.opacity(0.25), radius: 18, y: 6)
		.padding(.horizontal, 16)
		.tint(phase.tint)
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
			track
				.stroke(phase.tint.opacity(0.18), lineWidth: lineWidth)

			// Always here, so it drains and refills rather than being swapped for the spinner.
			track
				.trim(from: 0, to: phase.ringFraction ?? 0)
				.stroke(phase.tint, style: stroke)
				.rotationEffect(.degrees(-90))
				.opacity(phase.ringFraction == nil ? 0 : 1)

			if phase.ringFraction == nil {
				spinner
					.transition(.opacity)
			}

			Image(systemName: phase.symbol)
				.foregroundStyle(phase.tint)
				.contentTransition(reduceMotion ? .opacity : .symbolEffect(.replace))
		}
		.animation(.smooth(duration: 0.45), value: phase)
		.accessibilityHidden(true)
	}

	/// The angle comes from the clock, so it never jumps when the view updates.
	private var spinner: some View {
		TimelineView(.animation(paused: reduceMotion)) { context in
			let cycle = 1.2
			let turn = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: cycle) / cycle
			track
				.trim(from: 0, to: 0.3)
				.stroke(
					AngularGradient(
						colors: [phase.tint.opacity(0), phase.tint],
						center: .center,
						startAngle: .zero,
						endAngle: .degrees(108)
					),
					style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt)
				)
				.rotationEffect(.degrees(reduceMotion ? -90 : turn * 360))
		}
	}

	/// Inset by half the line, so the stroke stays inside the frame.
	private var track: some InsettableShape {
		Circle().inset(by: lineWidth / 2)
	}

	private var stroke: StrokeStyle {
		StrokeStyle(lineWidth: lineWidth, lineCap: .round)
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
					case .models: "cube"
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
					case .photos: "Downloading content"
					case .models: "Downloading 3D models"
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
						"\(Int64(progress.completed).formattedSize) of \(Int64(progress.total).formattedSize)"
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
			return "Everything you chose is downloaded"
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
