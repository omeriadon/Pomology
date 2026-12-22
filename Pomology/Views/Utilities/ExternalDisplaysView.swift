import SwiftUI

/// How many external displays a Mac or iPad supports, and the best picture it can send them.
struct ExternalDisplaysView: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.replacesDetail) private var replacesDetail
	@State private var device: Device?

	private var devices: [Device] {
		catalogue.devices.filter { ($0.category == "mac" || $0.category == "ipad") && $0.specs["externalDisplays"] != nil }
	}

	var body: some View {
		Form {
			Section {
				DevicePickerRow(title: "Mac or iPad", device: $device, devices: devices)
			}
			if let device {
				Section("Displays") {
					SpecLines(device: device, keys: ["externalDisplays", "externalDisplayMax", "fullExternalDisplay"])
				}
				if device.category == "mac" {
					Section("Ports") {
						SpecLines(device: device, keys: ["thunderboltPorts", "thunderboltVersion", "usbCPorts", "hdmi", "hdmiMax"])
					}
				}
				Section {
					RouteLink(route: .device(device.id)) {
						HStack {
							Label("Open \(device.name)", systemImage: "arrow.up.right.square")
							Spacer(minLength: 0)
							if replacesDetail {
								Image(systemName: "chevron.right")
									.font(.footnote.weight(.semibold))
									.foregroundStyle(.tertiary)
									.accessibilityHidden(true)
							}
						}
						.contentShape(.rect)
					}
				}
			} else {
				Section {
					UtilityPrompt(title: "Choose a Mac or iPad", symbol: "display.2", message: "See how many displays it supports and how sharp they can be.")
				}
			}
		}
		.formStyle(.grouped)
	}
}
