import SwiftUI

enum Route: Hashable {
	case category(DeviceCategory)
	case device(String)
	case part(String)
	case system(String)
	case settings
	case about
}

enum AppTab: Hashable {
	case devices, software, collection, more
}

enum SidebarDestination: Hashable {
	case category(DeviceCategory)
	case software
	case chips
	case accessory(Part.Kind)
	case collection
	case more
}

/// What's being browsed. List and table share it, so switching views keeps your place.
@Observable
final class Browser {
	static let maximumCompared = 3

	var tab = AppTab.devices
	var sidebarSelection: SidebarDestination? = .category(.iphone)
	var detailSelection: Route?
	var search = ""
	var compareSearch = ""
	var years: Set<Int> = []
	var chips: Set<String> = []
	var features: Set<String> = []
	var ownedOnly = false
	var sortOrder = [SpecComparator(rowID: "released", order: .reverse)]
	private(set) var comparedIDsByCategory: [DeviceCategory: [String]] = [:]

	var isFiltering: Bool { ownedOnly || !(years.isEmpty && chips.isEmpty && features.isEmpty) }

	func clearFilters() {
		years = []
		chips = []
		features = []
		ownedOnly = false
	}

	func results(in catalogue: Catalogue, saved: [SavedDevice], category: DeviceCategory) -> [Device] {
		let currentID = catalogue.currentDevice?.id
		return catalogue.devices(in: category).filter { device in
			(years.isEmpty || device.year.map(years.contains) == true)
				&& (chips.isEmpty || device.chipID.map(chips.contains) == true)
				&& features.allSatisfy { catalogue.row($0, for: device)?.value.bool == true }
				&& (!ownedOnly || saved.isOwned(device, currentDeviceID: currentID))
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

	func comparedIDs(for category: DeviceCategory) -> [String] {
		comparedIDsByCategory[category] ?? []
	}

	func isCompared(_ device: Device) -> Bool {
		guard let category = device.deviceCategory else { return false }
		return comparedIDs(for: category).contains(device.id)
	}

	func canCompareMore(for category: DeviceCategory) -> Bool {
		comparedIDs(for: category).count < Self.maximumCompared
	}

	func canCompareMore(for device: Device) -> Bool {
		guard let category = device.deviceCategory else { return false }
		return canCompareMore(for: category)
	}

	func toggleCompared(_ device: Device) {
		guard let category = device.deviceCategory else { return }
		var ids = comparedIDsByCategory[category] ?? []
		if let index = ids.firstIndex(of: device.id) {
			ids.remove(at: index)
		} else if ids.count < Self.maximumCompared {
			ids.append(device.id)
		}
		comparedIDsByCategory[category] = ids
	}

	func clearCompared(for category: DeviceCategory) {
		comparedIDsByCategory[category] = []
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
