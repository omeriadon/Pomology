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

/// A screen the tab bar can show: a pinned tab, the recent tab, or anything in All.
nonisolated enum AppTab: Hashable, Codable, Identifiable {
	case devices, software, chips, collection, settings, about
	case accessory(Part.Kind)

	var id: Self { self }

	/// Stable name for saving pins and telling bar items apart.
	var identifier: String {
		switch self {
			case .devices: "devices"
			case .software: "software"
			case .chips: "chips"
			case .collection: "collection"
			case .settings: "settings"
			case .about: "about"
			case let .accessory(kind): "accessory.\(kind.rawValue)"
		}
	}

	init?(identifier: String) {
		if let simple = [AppTab.devices, .software, .chips, .collection, .settings, .about].first(where: { $0.identifier == identifier }) {
			self = simple
			return
		}
		let prefix = "accessory."
		guard identifier.hasPrefix(prefix), let kind = Part.Kind(rawValue: String(identifier.dropFirst(prefix.count))) else { return nil }
		self = .accessory(kind)
	}

	/// What the recent tab shows before anything is picked, in order of preference.
	static let resting: [AppTab] = [.settings, .about, .chips, .software, .collection, .devices]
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

	static let maximumPinned = 3

	/// The open tab. Saved on this device, so the app relaunches where you left it.
	var tab = Defaults[.navigation].tab {
		didSet { saveNavigation() }
	}

	/// What each tab has pushed, oldest first. Saved alongside the tab.
	private var paths = Defaults[.navigation].paths {
		didSet { saveNavigation() }
	}

	/// The tabs pinned to the bar, in order. Saved to iCloud with the other settings.
	var pinnedTabs: [AppTab] = Array(Defaults[.pinnedTabs].compactMap(AppTab.init(identifier:)).prefix(Browser.maximumPinned)) {
		didSet { Defaults[.pinnedTabs] = pinnedTabs.map(\.identifier) }
	}

	/// The last two tabs picked from All, oldest first.
	private var picks = Defaults[.navigation].picks {
		didSet { saveNavigation() }
	}

	/// The bar's last slot: the newest pick that isn't pinned, or Settings until something is picked.
	var recentTab: AppTab {
		picks.reversed().first { !pinnedTabs.contains($0) }
			?? AppTab.resting.first { !pinnedTabs.contains($0) }
			?? .settings
	}

	/// What the bar shows, left to right, before the All button.
	var barTabs: [AppTab] { pinnedTabs + [recentTab] }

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
		Defaults[.navigation] = SavedNavigation(tab: tab, paths: paths, picks: picks)
	}

	/// Opens a tab the user picked from All, and makes it the recent tab unless it's pinned.
	func choose(_ choice: AppTab) {
		picks.removeAll { $0 == choice }
		picks.append(choice)
		if picks.count > 2 { picks.removeFirst(picks.count - 2) }
		if tab != choice { tab = choice }
	}

	/// Shows a tab as you move around the app. A tab that isn't in the bar becomes the recent tab.
	func reveal(_ destination: AppTab) {
		if barTabs.contains(destination) {
			if tab != destination { tab = destination }
		} else {
			choose(destination)
		}
	}

	/// Pins or unpins a tab. Unpinning the open tab keeps it open, as the recent tab.
	func togglePin(_ choice: AppTab) {
		if let index = pinnedTabs.firstIndex(of: choice) {
			pinnedTabs.remove(at: index)
			if tab == choice { choose(choice) }
		} else if pinnedTabs.count < Self.maximumPinned {
			pinnedTabs.append(choice)
		}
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
