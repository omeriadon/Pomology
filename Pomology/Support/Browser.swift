import Defaults
import SwiftUI

nonisolated enum Route: Hashable, Codable {
	case device(String)
	case part(String)
	case system(String)
	case settings
	case about
	/// A list of every part of one kind: chips, accessories or watch bands.
	case kind(Part.Kind)
}

nonisolated enum AppTab: String, Hashable, Codable {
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

/// Where you are: the sidebar item that is open and what the middle column shows.
struct BrowseLocation: Hashable {
	var destination: SidebarDestination
	var route: Route?
}

/// What's being browsed. List and table share it, so switching views keeps your place.
@Observable
final class Browser {
	static let maximumCompared = 3
	private static let maximumRemembered = 50

	/// The open tab. Saved on this device, so the app relaunches where you left it.
	var tab = Defaults[.navigation].tab {
		didSet { saveNavigation() }
	}

	/// What each tab has pushed, oldest first. Saved alongside the tab.
	private var paths = Defaults[.navigation].paths {
		didSet { saveNavigation() }
	}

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
	private(set) var history: [BrowseLocation] = []
	private(set) var historyPosition = 0

	var location: BrowseLocation {
		BrowseLocation(destination: sidebarSelection ?? .category(category), route: detailSelection)
	}

	var canGoBack: Bool { historyPosition > 0 }
	var canGoForward: Bool { historyPosition + 1 < history.count }

	/// Records the place now shown, and drops the places you'd have gone forward to.
	func remember(_ place: BrowseLocation) {
		guard history.isEmpty || history[historyPosition] != place else { return }
		if historyPosition + 1 < history.count { history.removeSubrange((historyPosition + 1)...) }
		history.append(place)
		if history.count > Self.maximumRemembered { history.removeFirst(history.count - Self.maximumRemembered) }
		historyPosition = history.count - 1
	}

	/// The stack for one tab. Pass it to a `NavigationStack`, and every link pushed there is kept.
	func path(for tab: AppTab) -> Binding<[Route]> {
		Binding(
			get: { self.paths[tab] ?? [] },
			set: { self.paths[tab] = $0.isEmpty ? nil : $0 }
		)
	}

	private func saveNavigation() {
		Defaults[.navigation] = SavedNavigation(tab: tab, paths: paths)
	}

	func goBack() {
		guard canGoBack else { return }
		historyPosition -= 1
		show(history[historyPosition])
	}

	func goForward() {
		guard canGoForward else { return }
		historyPosition += 1
		show(history[historyPosition])
	}

	private func show(_ place: BrowseLocation) {
		if sidebarSelection != place.destination { sidebarSelection = place.destination }
		if detailSelection != place.route { detailSelection = place.route }
	}

	/// Puts a route in the detail column in place of what's there, and moves the sidebar to the
	/// column it belongs to.
	func open(_ route: Route, in catalogue: Catalogue) {
		if let column = column(for: route, in: catalogue), sidebarSelection != column {
			sidebarSelection = column
		}
		if detailSelection != route { detailSelection = route }
	}

	private func column(for route: Route, in catalogue: Catalogue) -> SidebarDestination? {
		let current = sidebarSelection ?? .category(category)
		switch route {
			case let .device(id):
				guard let deviceCategory = catalogue.device(id)?.deviceCategory else { return nil }
				return current == .category(deviceCategory) ? nil : .category(deviceCategory)
			case let .system(id):
				return catalogue.system(id) != nil && current != .software ? .software : nil
			case let .part(id):
				guard let part = catalogue.parts[id] else { return nil }
				let column: SidebarDestination = Part.Kind.chipKinds.contains(part.type) ? .chips : .accessory(part.type)
				return current == column ? nil : column
			case .settings, .about:
				return current == .more ? nil : .more
			case let .kind(kind):
				let column: SidebarDestination = Part.Kind.chipKinds.contains(kind) ? .chips : .accessory(kind)
				return current == column ? nil : column
		}
	}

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
				&& features.allSatisfy { key in
					catalogue.row(key, for: device)?.value.bool == true
				}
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
		let chipNames = [device.chipID.flatMap { catalogue.parts[$0]?.name }].compactMap(\.self)
		let finishNames = device.finishes.map(\.name)
		let modelIDs = device.specs["modelIdentifier"]?.value.strings ?? []
		let searchable = ([device.name] + chipNames + finishNames + modelIDs).joined(separator: " ")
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
