import SwiftUI

/// The adapter for a device's fastest wired charge, and how it charges wirelessly.
struct ChargerCheckView: View {
	@Environment(\.catalogue) private var catalogue
	@State private var device: Device?

	private var devices: [Device] {
		let categories: [DeviceCategory] = [.iphone, .ipad, .mac, .watch]
		return catalogue.devices.filter { device in
			categories.contains { $0.rawValue == device.category }
		}
	}

	var body: some View {
		Form {
			Section {
				DevicePickerRow(title: "Device", device: $device, devices: devices)
			}
			if let device {
				wired(device)
				wireless(device)
			} else {
				Section {
					UtilityPrompt(title: "Choose a Device", symbol: "bolt.fill", message: "See the adapter for its fastest charge, and its wireless options.")
				}
			}
		}
		.formStyle(.grouped)
	}

	private func wired(_ device: Device) -> some View {
		Section("Wired") {
			SpecLines(device: device, keys: ["fastChargeAdapter", "fastChargeTime", "fastChargeTo80", "port"])
			// A Mac's adapter depends on the chip it's configured with.
			ForEach(device.configurations ?? []) { configuration in
				let included = configuration.specs["powerAdapter"]?.value.numbers ?? []
				let optional = configuration.specs["powerAdapterToOrder"]?.value.numbers ?? []
				if !included.isEmpty || !optional.isEmpty {
					VStack(alignment: .leading, spacing: 2) {
						Text(configuration.name)
							.font(.subheadline)
						if !included.isEmpty {
							Text("Included: \(watts(included))")
								.font(.caption)
								.foregroundStyle(.secondary)
						}
						if !optional.isEmpty {
							Text("Configure to order: \(watts(optional))")
								.font(.caption)
								.foregroundStyle(.secondary)
						}
					}
				}
			}
		}
	}

	@ViewBuilder private func wireless(_ device: Device) -> some View {
		let keys = ["wirelessCharging", "magSafe", "magSafePort"].filter { catalogue.row($0, for: device) != nil }
		if !keys.isEmpty {
			Section(device.category == "mac" ? "MagSafe" : "Wireless") {
				SpecLines(device: device, keys: keys)
			}
		}
	}

	private func watts(_ values: [Double]) -> String {
		values.map { "\($0.trimmed()) W" }.joined(separator: ", ")
	}
}
