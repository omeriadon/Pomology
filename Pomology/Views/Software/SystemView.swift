import SwiftUI

struct SystemView: View {
	@Environment(\.catalogue) private var catalogue
	let system: OperatingSystem

	var body: some View {
		let equivalents = catalogue.equivalents(of: system)
		let debuted = catalogue.groups(debutingWith: system)
		let families = catalogue.supportedFamilies(for: system)
		ScrollView {
			VStack(alignment: .leading, spacing: 30) {
				header

				if !equivalents.isEmpty {
					titled("Equivalents") {
						LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), alignment: .top)], alignment: .leading, spacing: 16) {
							ForEach(equivalents) { equivalent in
								NavigationLink(value: Route.system(equivalent.id)) {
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
								NavigationLink(value: Route.device(family.earliest.primary.id)) {
									HStack(spacing: 12) {
										DeviceArt(device: family.earliest.primary)
											.frame(width: 24, height: 32)
										Text(family.label)
										Spacer()
										Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(.tertiary)
									}
									.padding(.vertical, 8)
									.contentShape(.rect)
								}
								.buttonStyle(.plain)
								.contextMenu {
									if family.count == 1 {
										DeviceActions(group: family.earliest)
									}
								}
								if family != families.last { Divider() }
							}
						}
					}
				}
			}
			.frame(maxWidth: 680, alignment: .leading)
			.padding(20)
			.frame(maxWidth: .infinity)
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
		.navigationTitle(system.title)
		.toolbarTitleDisplayMode(.inline)
	}

	private var header: some View {
		VStack(spacing: 12) {
			SystemIcon(system: system, size: 160)
			Text(system.title)
				.font(.largeTitle.bold())
				.multilineTextAlignment(.center)
				.accessibilityAddTraits(.isHeader)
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
		.frame(maxWidth: .infinity)
	}

	private func titled(_ title: String, @ViewBuilder content: () -> some View) -> some View {
		VStack(alignment: .leading, spacing: 10) {
			Text(title)
				.font(.title2.bold())
				.accessibilityAddTraits(.isHeader)
			content()
		}
	}

	private func empty(_ text: String) -> some View {
		Text(text).foregroundStyle(.secondary)
	}

	private func deviceList(_ groups: [DeviceGroup]) -> some View {
		VStack(alignment: .leading, spacing: 0) {
			ForEach(groups) { group in
				NavigationLink(value: Route.device(group.primary.id)) {
					HStack(spacing: 12) {
						DeviceArt(device: group.primary)
							.frame(width: 24, height: 32)
						Text(group.name)
						Spacer()
						Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(.tertiary)
					}
					.padding(.vertical, 8)
					.contentShape(.rect)
				}
				.buttonStyle(.plain)
				.contextMenu { DeviceActions(group: group) }
				if group != groups.last { Divider() }
			}
		}
	}
}
