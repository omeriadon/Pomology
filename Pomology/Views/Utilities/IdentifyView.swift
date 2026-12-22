import SwiftUI

/// Type a model number such as A2848, or a model identifier such as iPhone15,2, and see which devices it belongs to.
struct IdentifyView: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.replacesDetail) private var replacesDetail
	@State private var query = ""

	var body: some View {
		let matches = DeviceIdentifier.matches(query, in: catalogue)
		let isBlank = query.trimmingCharacters(in: .whitespaces).isEmpty
		Form {
			Section {
				TextField("Model number or identifier", text: $query)
					.autocorrectionDisabled()
				#if os(iOS)
					.textInputAutocapitalization(.never)
				#endif
				if let own = CurrentDevice.identifier, query != own {
					Button("Use This Device's Identifier", systemImage: "iphone.gen3") { query = own }
				}
			} footer: {
				Text("Model numbers are on the back or in Settings, such as A2848. Identifiers look like iPhone15,2 or Mac16,1.")
			}

			if isBlank {
				Section {
					UtilityPrompt(title: "Identify a Device", symbol: "magnifyingglass", message: "Type a model number or identifier above.")
				}
			} else if matches.isEmpty {
				Section {
					UtilityPrompt(title: "No Match", symbol: "questionmark.circle", message: "No device in the catalogue has that number or identifier.")
				}
				let similar = suggestions
				if !similar.isEmpty {
					Section("Did You Mean") {
						ForEach(similar) { deviceRow($0) }
					}
				}
			} else {
				Section(matches.count == 1 ? "Match" : "\(matches.count) Matches") {
					ForEach(matches) { deviceRow($0) }
				}
			}
		}
		.formStyle(.grouped)
	}

	/// Close matches by name, chip or number, when the exact one isn't in the catalogue.
	private var suggestions: [Device] {
		guard let scores = DeviceSearch.scores(for: catalogue.devices, query: query, in: catalogue) else { return [] }
		return Array(catalogue.devices.filter { scores[$0.id] != nil }.sorted { (scores[$0.id] ?? 0) > (scores[$1.id] ?? 0) }.prefix(5))
	}

	private func deviceRow(_ device: Device) -> some View {
		let numbers = (device.specs["modelNumbers"]?.value.strings ?? []) + (device.specs["modelIdentifier"]?.value.strings ?? [])
		return RouteLink(route: .device(device.id)) {
			CatalogueRow(title: device.name, detail: numbers.isEmpty ? nil : numbers.joined(separator: ", "), showsChevron: replacesDetail) { _ in
				DeviceArt(device: device)
			}
		}
	}
}
