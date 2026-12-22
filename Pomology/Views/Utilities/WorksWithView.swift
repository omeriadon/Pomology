import SwiftUI

/// Pick a device to see the Pencils, keyboards and accessories that work with it, or pick an accessory to see its devices.
struct WorksWithView: View {
	private enum Mode: String, CaseIterable, Identifiable {
		case device = "Device"
		case accessory = "Accessory"
		var id: Self { self }
	}

	@Environment(\.catalogue) private var catalogue
	@Environment(\.replacesDetail) private var replacesDetail
	@State private var mode = Mode.device
	@State private var device: Device?
	@State private var partID = ""

	/// The devices that list at least one compatible accessory.
	private var devices: [Device] {
		catalogue.devices.filter { device in
			Self.keys.contains { key in !(device.specs[key]?.value.strings.filter { $0 != "none" } ?? []).isEmpty }
		}
	}

	private static let keys = ["pencils", "keyboards", "accessories"]

	/// The accessories at least one device works with.
	private var accessories: [Part] {
		let kinds: [Part.Kind] = [.pencil, .keyboard, .accessory]
		return catalogue.parts.values
			.filter { kinds.contains($0.type) && !catalogue.devices(using: $0).isEmpty }
			.sorted { ($0.type.rawValue, $0.name) < ($1.type.rawValue, $1.name) }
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
			if mode == .device {
				deviceResults
			} else {
				accessoryResults
			}
		}
		.formStyle(.grouped)
	}

	@ViewBuilder private var deviceResults: some View {
		if let device {
			let groups: [(title: String, key: String)] = [("Apple Pencil", "pencils"), ("Keyboards", "keyboards"), ("Accessories", "accessories")]
			let shown = groups.filter { device.specs[$0.key] != nil }
			ForEach(shown, id: \.key) { group in
				let parts = (device.specs[group.key]?.value.strings ?? []).filter { $0 != "none" }.compactMap { catalogue.parts[$0] }
				Section(group.title) {
					if parts.isEmpty {
						Text("None listed for this device.")
							.foregroundStyle(.secondary)
					}
					ForEach(parts) { partRow($0) }
				}
			}
			if shown.isEmpty {
				Section {
					UtilityPrompt(title: "Nothing Listed", symbol: "puzzlepiece.extension", message: "The catalogue lists no accessories for \(device.name).")
				}
			}
		} else {
			Section {
				UtilityPrompt(title: "Choose a Device", symbol: "puzzlepiece.extension", message: "See which Apple Pencils, keyboards and accessories work with it.")
			}
		}
	}

	@ViewBuilder private var accessoryResults: some View {
		if let part = catalogue.parts[partID] {
			let users = catalogue.devices(using: part)
			let categories = DeviceCategory.allCases.filter { category in users.contains { $0.category == category.rawValue } }
			ForEach(categories) { category in
				accessoryCategorySection(category, users: users)
			}
		} else {
			Section {
				UtilityPrompt(title: "Choose an Accessory", symbol: "puzzlepiece.extension", message: "See every device it works with.")
			}
		}
	}

	private func accessoryCategorySection(_ category: DeviceCategory, users: [Device]) -> some View {
		let matching = users.filter { $0.category == category.rawValue }
		return Section(category.title) {
			ForEach(matching) { user in
				RouteLink(route: .device(user.id)) {
					CatalogueRow(title: user.name, detail: user.year.map(String.init), showsChevron: replacesDetail) { _ in
						DeviceArt(device: user)
					}
				}
			}
		}
	}

	private func partRow(_ part: Part) -> some View {
		RouteLink(route: .part(part.id)) {
			CatalogueRow(title: part.name, showsChevron: replacesDetail) { _ in
				PartArt(part: part)
			}
		}
	}
}
