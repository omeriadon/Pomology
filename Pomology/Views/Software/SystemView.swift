import SwiftUI

struct SystemView: View {
	@Environment(\.catalogue) private var catalogue
	let system: OperatingSystem

	var body: some View {
		let equivalents = catalogue.equivalents(of: system)
		let debuted = catalogue.devices(debutingWith: system)
		let families = catalogue.supportedFamilies(for: system)
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 30) {
				header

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
									HStack(spacing: 12) {
										DeviceArt(device: family.earliest)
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
										DeviceActions(device: family.earliest)
									}
								}
								if family != families.last { Divider() }
							}
						}
					}
				}
			}
			.padding(.bottom, 20)
		}
		.detailHeaderScroll(isWhite: isWhite)
		.returnsToTop(for: system.id)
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

	private func deviceList(_ devices: [Device]) -> some View {
		VStack(alignment: .leading, spacing: 0) {
			ForEach(devices) { device in
				RouteLink(route: .device(device.id)) {
					HStack(spacing: 12) {
						DeviceArt(device: device)
							.frame(width: 24, height: 32)
						Text(device.name)
						Spacer()
						Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(.tertiary)
					}
					.padding(.vertical, 8)
					.contentShape(.rect)
				}
				.buttonStyle(.plain)
				.contextMenu { DeviceActions(device: device) }
				if device != devices.last { Divider() }
			}
		}
	}
}
