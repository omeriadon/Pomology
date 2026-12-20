import Defaults
import SwiftUI

struct SystemView: View {
	@Environment(\.catalogue) private var catalogue
	@Default(.combineVariants) private var combineVariants
	let system: OperatingSystem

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
				header

				if !wallpapers.isEmpty {
					WallpapersButton(wallpapers: wallpapers)
				}

				if !equivalents.isEmpty {
					titled("Equivalents") {
						LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), alignment: .top)], alignment: .leading, spacing: 16) {
							ForEach(equivalents) { equivalent in
								RouteLink(route: .system(equivalent.id)) {
									VStack(spacing: 8) {
										SystemIcon(system: equivalent, size: 72)
										Text(equivalent.title)
											.font(.subheadline)
											.multilineTextAlignment(.center)
									}
									.frame(maxWidth: .infinity)
									.contentShape(.rect)
								}
								.buttonStyle(.plain)
							}
						}
					}
				}

				titled("Debuted With") {
					if debuted.isEmpty {
						empty("No devices in the catalogue launched with \(system.title).")
					} else {
						deviceList(debuted)
					}
				}

				titled("Supported Devices") {
					if families.isEmpty {
						empty("No devices in the catalogue run \(system.title).")
					} else {
						VStack(alignment: .leading, spacing: 0) {
							ForEach(families) { family in
								RouteLink(route: .device(family.earliest.id)) {
									CatalogueRow(title: family.label) { _ in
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

				if let previous {
					titled("Dropped This Year") {
						if dropped.isEmpty {
							empty("Every device in the catalogue that ran \(previous.title) runs \(system.title).")
						} else {
							deviceList(dropped)
						}
					}
				}

				if !betas.isEmpty {
					titled("Betas") {
						VStack(alignment: .leading, spacing: 0) {
							ForEach(betas) { timeline in
								BetaTimelineRow(timeline: timeline)
								if timeline != betas.last { Divider() }
							}
						}
					}
				}
			}
			.padding(.bottom, 20)
		}
		.detailHeaderScroll(isWhite: isWhite)
		.returnsToTop(for: system.id)
		.shareLinkToolbar(.system(system.id), title: system.title)
	}

	/// An icon with a dark version is drawn for both appearances, so it doesn't get the white.
	private var isWhite: Bool {
		system.icon.darkVariant != true
	}

	private var header: some View {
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

	private func titled(_ title: String, @ViewBuilder content: () -> some View) -> some View {
		VStack(alignment: .leading, spacing: 10) {
			Text(title)
				.font(.title2.bold())
				.accessibilityAddTraits(.isHeader)
			content()
		}
		.frame(maxWidth: 680, alignment: .leading)
		.padding(.horizontal, 20)
		.frame(maxWidth: .infinity)
	}

	private func empty(_ text: String) -> some View {
		Text(text).foregroundStyle(.secondary)
	}

	private func deviceList(_ entries: [DeviceEntry]) -> some View {
		VStack(alignment: .leading, spacing: 0) {
			ForEach(entries) { entry in
				DeviceListRow(entry: entry)
				if entry.id != entries.last?.id { Divider() }
			}
		}
	}
}
