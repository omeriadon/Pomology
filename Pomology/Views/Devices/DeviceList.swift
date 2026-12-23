import Defaults
import SwiftUI

struct DeviceList: View {
	@Environment(\.catalogue) private var catalogue
	@Default(.combineVariants) private var combineVariants
	let devices: [Device]
	var selection: Binding<Route?>?

	var body: some View {
		Group {
			if let selection {
				PromptList(selection: selection) {
					rows(selectable: true)
				}
			} else {
				List {
					rows(selectable: false)
				}
			}
		}
		.scrollContentBackground(.hidden)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.listStyle(.inset)
		.headersScroll()
	}

	/// The devices grouped by year of release, in the order they're sorted.
	private var yearSections: [YearSection] {
		let currentDeviceID = catalogue.currentDevice?.id
		var years: [Int?] = []
		var devicesByYear: [Int?: [Device]] = [:]
		for device in devices {
			if devicesByYear[device.year] == nil { years.append(device.year) }
			devicesByYear[device.year, default: []].append(device)
		}
		return years.map { year in
			YearSection(
				year: year,
				entries: DeviceEntry.rows(for: devicesByYear[year] ?? [], combine: combineVariants, currentDeviceID: currentDeviceID)
			)
		}
	}

	private func rows(selectable: Bool) -> some View {
		ForEach(yearSections) { section in
			Section {
				ForEach(section.entries) { entry in
					DeviceListRow(entry: entry, selectable: selectable)
				}
			} header: {
				Text(section.title)
			}
		}
	}
}

/// The devices released in one year, shown under that year's heading.
private struct YearSection: Identifiable {
	let year: Int?
	var entries: [DeviceEntry]

	var id: Int? { year }
	var title: String { year.map { String($0) } ?? String(localized: "Unknown Year") }
}
