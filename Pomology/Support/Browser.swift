import SwiftUI

enum Route: Hashable {
	case device(String)
	case part(String)
	case system(String)
}

enum AppTab: Hashable {
	case devices, compare, parts, software, bookmarks
}

/// What's being browsed. List and table share it, so switching views keeps your place.
@Observable
final class Browser {
	static let maximumCompared = 3

	var tab = AppTab.devices
	var search = ""
	var years: Set<Int> = []
	var chips: Set<String> = []
	var features: Set<String> = []
	var ownedOnly = false
	var sortOrder = [SpecComparator(rowID: "released", order: .reverse)]
	private(set) var comparedIDs: [String] = []

	var isFiltering: Bool { ownedOnly || !(years.isEmpty && chips.isEmpty && features.isEmpty) }

	func clearFilters() {
		years = []
		chips = []
		features = []
		ownedOnly = false
	}

	func results(in catalogue: Catalogue, saved: [SavedDevice]) -> [Device] {
		catalogue.devices.filter { device in
			(years.isEmpty || device.year.map(years.contains) == true)
				&& (chips.isEmpty || device.chipID.map(chips.contains) == true)
				&& features.allSatisfy { catalogue.row($0, for: device)?.value.bool == true }
				&& (!ownedOnly || saved.isOn(\.isOwned, for: device))
				&& matchesSearch(device, catalogue)
		}
		.sorted { left, right in
			for comparator in sortOrder {
				let result = comparator.compare(left, right)
				if result != .orderedSame { return result == .orderedAscending }
			}
			return left.name.localizedStandardCompare(right.name) == .orderedAscending
		}
	}

	private func matchesSearch(_ device: Device, _ catalogue: Catalogue) -> Bool {
		let text = search.trimmingCharacters(in: .whitespaces)
		guard !text.isEmpty else { return true }
		let chip = device.chipID.flatMap { catalogue.parts[$0]?.name } ?? ""
		let searchable = ([device.name, chip] + device.finishes.map(\.name)).joined(separator: " ")
		return text.split(separator: " ").allSatisfy { searchable.localizedStandardContains($0) }
	}

	func isCompared(_ device: Device) -> Bool { comparedIDs.contains(device.id) }
	var canCompareMore: Bool { comparedIDs.count < Self.maximumCompared }

	func toggleCompared(_ device: Device) {
		if let index = comparedIDs.firstIndex(of: device.id) {
			comparedIDs.remove(at: index)
		} else if canCompareMore {
			comparedIDs.append(device.id)
		}
	}
}

/// Sorts devices by any spec, so the table's columns can come from the data.
struct SpecComparator: SortComparator, Hashable {
	let rowID: String
	var order: SortOrder = .forward

	func compare(_ lhs: Device, _ rhs: Device) -> ComparisonResult {
		if rowID == "name" {
			let result = lhs.name.localizedStandardCompare(rhs.name)
			guard order == .reverse, result != .orderedSame else { return result }
			return result == .orderedAscending ? .orderedDescending : .orderedAscending
		}
		let catalogue = Catalogue.bundled
		return SpecRow.compare(catalogue.row(rowID, for: lhs), catalogue.row(rowID, for: rhs), order: order)
	}
}
