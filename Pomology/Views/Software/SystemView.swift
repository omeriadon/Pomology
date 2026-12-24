import Defaults
import SwiftUI

struct SystemView: View {
	@Environment(\.catalogue) private var catalogue
	@Default(.combineVariants) private var combineVariants
	let system: OperatingSystem

	/// An icon with a dark version is drawn for both appearances, so it doesn't get the white. Nor does the drawn one that stands in for an icon.
	private var isWhite: Bool {
		system.icon.asset != nil && system.icon.darkVariant != true
	}

	var body: some View {
		let equivalents = catalogue.equivalents(of: system)
		let debuted = DeviceEntry.rows(
			for: catalogue.devices(debutingWith: system),
			combine: combineVariants,
			currentDeviceID: catalogue.currentDevice?.id
		)
		let families = catalogue.supportedFamilies(for: system)
		let previous = catalogue.previousVersion(of: system)
		let dropped = DeviceEntry.rows(
			for: catalogue.devices(droppedBy: system),
			combine: combineVariants,
			currentDeviceID: catalogue.currentDevice?.id
		)
		let betas = catalogue.betaTimelines(for: system)
		let wallpapers = catalogue.wallpapers(for: system)
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 30) {
				SystemHeader(system: system, isWhite: isWhite)

				if !wallpapers.isEmpty {
					WallpapersButton(wallpapers: wallpapers)
				}

				if let features = system.features, !features.isEmpty {
					SystemSection(title: "Features") {
						EventHighlightList(highlights: features, sources: system.sources)
							.eventCard()
					}
				}

				if !equivalents.isEmpty {
					SystemSection(title: "Equivalents") {
						SystemEquivalentsGrid(equivalents: equivalents)
					}
				}

				SystemSection(title: "Debuted With") {
					if debuted.isEmpty {
						Text("No devices in the catalogue launched with \(system.title).")
							.foregroundStyle(.secondary)
					} else {
						SystemDeviceList(entries: debuted)
					}
				}

				SystemSection(title: "Supported Devices") {
					if families.isEmpty {
						Text("No devices in the catalogue run \(system.title).")
							.foregroundStyle(.secondary)
					} else {
						SystemSupportedFamilies(families: families)
					}
				}

				if let previous {
					SystemSection(title: "Dropped This Year") {
						if dropped.isEmpty {
							Text("Every device in the catalogue that ran \(previous.title) runs \(system.title).")
								.foregroundStyle(.secondary)
						} else {
							SystemDeviceList(entries: dropped)
						}
					}
				}

				if !betas.isEmpty {
					SystemSection(title: "Betas") {
						SystemBetasList(betas: betas)
					}
				}
			}
			.padding(.bottom, 20)
		}
		.detailHeaderScroll(isWhite: isWhite)
		.returnsToTop(for: system.id)
		.shareCardToolbar(.system(system.id), title: system.title, artwork: SystemShareIcon.artwork(for: system), SystemShareCard.backdrop(wallpapers.first)) {
			SystemShareCard(system: system, wallpaper: wallpapers.first)
		}
	}
}

private struct SystemHeader: View {
	let system: OperatingSystem
	let isWhite: Bool

	var body: some View {
		DetailHeader(isWhite: isWhite, title: system.title) {
			SystemIcon(system: system, size: 220)
		} subtitle: {
			if let year = system.year {
				Text("Introduced \(Text(String(year)).monospaced())")
					.foregroundStyle(.secondary)
					.contextMenu {
						if let source = system.introduced.evidence?.first.flatMap({ system.sources[$0.source] }) {
							Link(destination: source.url) { Label("Open Source", systemImage: "safari") }
						}
					}
			}
		}
	}
}

private struct SystemSection<Content: View>: View {
	let title: String
	@ViewBuilder let content: Content

	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			Text(title)
				.font(.title2.bold())
				.accessibilityAddTraits(.isHeader)
			content
		}
		.frame(maxWidth: 680, alignment: .leading)
		.padding(.horizontal, 20)
		.frame(maxWidth: .infinity)
	}
}

private struct SystemEquivalentsGrid: View {
	let equivalents: [OperatingSystem]

	var body: some View {
		LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), alignment: .top)], alignment: .leading, spacing: 16) {
			ForEach(equivalents) { equivalent in
				RouteLink(route: .system(equivalent.id)) {
					VStack(spacing: 8) {
						SystemIcon(system: equivalent, size: 72)
						HStack(spacing: 3) {
							Text(equivalent.title)
								.font(.subheadline)
								.multilineTextAlignment(.center)
							Image(systemName: "chevron.right")
								.font(.caption2.weight(.semibold))
								.foregroundStyle(.tertiary)
								.accessibilityHidden(true)
						}
					}
					.frame(maxWidth: .infinity)
					.contentShape(.rect)
				}
				.buttonStyle(.plain)
			}
		}
	}
}

private struct SystemDeviceList: View {
	let entries: [DeviceEntry]

	var body: some View {
		VStack(alignment: .leading, spacing: 0) {
			ForEach(entries) { entry in
				DeviceListRow(entry: entry, showsChevron: true)
				if entry.id != entries.last?.id { Divider() }
			}
		}
	}
}

private struct SystemSupportedFamilies: View {
	let families: [Catalogue.SupportedFamily]

	var body: some View {
		VStack(alignment: .leading, spacing: 0) {
			ForEach(families) { family in
				RouteLink(route: .device(family.earliest.id)) {
					CatalogueRow(title: family.label, showsChevron: true) { _ in
						DeviceArt(device: family.earliest)
					}
				}
				.contextMenu {
					if family.count == 1 {
						DeviceActions(device: family.earliest)
					}
				}
				if family != families.last { Divider() }
			}
		}
	}
}

private struct SystemBetasList: View {
	let betas: [BetaTimeline]

	var body: some View {
		VStack(alignment: .leading, spacing: 0) {
			ForEach(betas) { timeline in
				BetaTimelineRow(timeline: timeline, showsChevron: true)
				if timeline != betas.last { Divider() }
			}
		}
	}
}

#if DEBUG
	/// Sample values, decoded so the preview doesn't depend on what's downloaded.
	private struct SystemFeaturesPreview: View {
		var body: some View {
			if let system = try? JSONDecoder().decode(OperatingSystem.self, from: Data(Self.sample.utf8)) {
				NavigationStack { SystemView(system: system) }
					.environment(Browser())
			} else {
				Text("The sample didn't decode.")
			}
		}

		private static let sample = """
		{"id": "ios-18", "platform": "iOS", "version": 18, "introduced": {"value": "2024-06-11"}, "released": {"value": "2024-09-17"}, "icon": {"asset": "Systems/ios-18"}, "sources": {}, "features": [
		{"title": "Home Screen customisation", "description": "Put icons and widgets anywhere, and tint them.", "symbol": "apps.iphone", "evidence": []},
		{"title": "Control Centre", "description": "Several pages of controls that can be rearranged and resized, including ones from other apps.", "symbol": "switch.2", "evidence": []},
		{"title": "Passwords", "description": "A separate app for passwords, passkeys and verification codes.", "symbol": "key.fill", "evidence": []}
		]}
		"""
	}

	#Preview("Phone", traits: .fixedLayout(width: 393, height: 1100)) {
		SystemFeaturesPreview().preferredColorScheme(.light)
	}

	#Preview("Phone, dark", traits: .fixedLayout(width: 393, height: 1100)) {
		SystemFeaturesPreview().preferredColorScheme(.dark)
	}

	#Preview("Mac", traits: .fixedLayout(width: 1100, height: 900)) {
		SystemFeaturesPreview().preferredColorScheme(.light)
	}

	#Preview("Mac, dark", traits: .fixedLayout(width: 1100, height: 900)) {
		SystemFeaturesPreview().preferredColorScheme(.dark)
	}
#endif
