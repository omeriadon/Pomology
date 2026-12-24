import Defaults
import SwiftUI

/// Pick a device or an accessory to see what Apple charges for each of its repairs.
struct RepairCostsView: View {
	private enum Mode: String, CaseIterable, Identifiable {
		case device = "Device"
		case accessory = "Accessory"
		var id: Self { self }
	}

	@Environment(\.catalogue) private var catalogue
	@Default(.region) private var region
	@State private var mode = Mode.device
	@State private var device: Device?
	@State private var partID = ""

	private var devices: [Device] {
		catalogue.devices.filter { catalogue.repairs(for: $0.id, in: region) != nil }
	}

	private var accessories: [Part] {
		catalogue.parts.values
			.filter { catalogue.repairs(for: $0.id, in: region) != nil }
			.sorted { ($0.type.rawValue, $0.name) < ($1.type.rawValue, $1.name) }
	}

	private var pickedID: String? {
		switch mode {
			case .device: device?.id
			case .accessory: partID.isEmpty ? nil : partID
		}
	}

	var body: some View {
		Form {
			Section {
				Picker("Start from", selection: $mode) {
					ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
				}
				.pickerStyle(.segmented)
				.labelsHidden()
				if mode == .device {
					DevicePickerRow(title: "Device", device: $device, devices: devices)
				} else {
					Picker("Accessory", selection: $partID) {
						Text("Choose").tag("")
						ForEach(accessories) { Text($0.name).tag($0.id) }
					}
				}
			}
			Section {
				if let pickedID {
					if let costs = catalogue.repairs(for: pickedID, in: region) {
						RepairCostsTable(costs: costs, region: region)
					} else {
						// The region can change after something is picked.
						UtilityPrompt(title: "No Prices Listed", symbol: "wrench.and.screwdriver", message: "Apple lists no repair prices for it in your region.")
					}
				} else {
					UtilityPrompt(
						title: mode == .device ? "Choose a Device" : "Choose an Accessory",
						symbol: "wrench.and.screwdriver",
						message: "See what Apple charges for each repair, with and without AppleCare+."
					)
				}
			}
		}
		.formStyle(.grouped)
	}
}
