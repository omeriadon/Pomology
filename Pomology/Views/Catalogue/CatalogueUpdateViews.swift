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
			case .idle, .checking: String(localized: "Checking for updates")
			case let .working(progress):
				switch progress.stage {
					case .downloading: String(localized: "Downloading")
					case .extracting: String(localized: "Extracting")
					case .checking: String(localized: "Checking the new data")
					case .photos: String(localized: "Downloading content")
					case .models: String(localized: "Downloading 3D models")
				}
			case .finished: String(localized: "Download complete")
			case .failed: String(localized: "Couldn't update the catalogue")
			case .needsNewerApp: String(localized: "Update Pomology")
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
