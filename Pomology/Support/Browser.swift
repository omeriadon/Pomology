import Defaults
import SwiftUI

enum Route: Hashable {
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
	var sidebarSelection: SidebarDestination? = .category(Defaults[.deviceCategory]) {
		didSet {
			if case let .category(selected) = sidebarSelection { category = selected }
		}
	}

	/// The device type last looked at, kept while other screens are open.
	private(set) var category = Defaults[.deviceCategory] {
		didSet { Defaults[.deviceCategory] = category }
	}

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

	func results(in catalogue: Catalogue, saved: [SavedDevice], category: DeviceCategory) -> [DeviceGroup] {
		let currentID = catalogue.currentDevice?.id
		return catalogue.groups(in: category).filter { group in
			(years.isEmpty || group.variants.contains { $0.year.map(years.contains) == true })
				&& (chips.isEmpty || group.variants.contains { $0.chipID.map(chips.contains) == true })
				&& features.allSatisfy { key in
					group.variants.contains { catalogue.row(key, for: $0)?.value.bool == true }
				}
				&& (!ownedOnly || saved.isAnyOwned(in: group, currentDeviceID: currentID))
				&& matchesSearch(group, catalogue)
		}
		.sorted { left, right in
			for comparator in sortOrder {
				let result = comparator.compare(left, right)
				if result != .orderedSame { return result == .orderedAscending }
			}
			return left.name.localizedStandardCompare(right.name) == .orderedAscending
		}
	}

	private func matchesSearch(_ group: DeviceGroup, _ catalogue: Catalogue) -> Bool {
		let text = search.trimmingCharacters(in: .whitespaces)
		guard !text.isEmpty else { return true }
		let chipNames = group.variants.compactMap { $0.chipID.flatMap { catalogue.parts[$0]?.name } }
		let finishNames = group.variants.flatMap { $0.finishes.map(\.name) }
		let variantNames = group.variants.map(\.name) + group.variants.compactMap(\.sizeLabel)
		let modelIDs = group.variants.flatMap { $0.specs["modelIdentifier"]?.value.strings ?? [] }
		let searchable = ([group.name] + variantNames + chipNames + finishNames + modelIDs).joined(separator: " ")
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

	func replaceCompared(_ old: Device, with new: Device) {
		guard let category = old.deviceCategory, old.id != new.id else { return }
		var ids = comparedIDsByCategory[category] ?? []
		guard let index = ids.firstIndex(of: old.id), !ids.contains(new.id) else { return }
		ids[index] = new.id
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

	func compare(_ lhs: DeviceGroup, _ rhs: DeviceGroup) -> ComparisonResult {
		if rowID == "name" {
			let result = lhs.name.localizedStandardCompare(rhs.name)
			guard order == .reverse, result != .orderedSame else { return result }
			return result == .orderedAscending ? .orderedDescending : .orderedAscending
		}
		let catalogue = Catalogue.bundled
		return SpecRow.compare(representativeRow(for: lhs, in: catalogue), representativeRow(for: rhs, in: catalogue), order: order)
	}

	private func representativeRow(for group: DeviceGroup, in catalogue: Catalogue) -> SpecRow? {
		let rows = group.variants.compactMap { catalogue.row(rowID, for: $0) }
		let known = rows.filter(\.isKnown)
		guard !known.isEmpty else { return rows.first ?? catalogue.row(rowID, for: group.primary) }
		let ranked = known.compactMap { row in row.rank.map { (row, $0) } }
		if ranked.count == known.count {
			let best = order == .forward
				? ranked.min { $0.1 < $1.1 }
				: ranked.max { $0.1 < $1.1 }
			return best?.0
		}
		return known.first
	}
}
