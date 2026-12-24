import Defaults
import SwiftUI

nonisolated enum Route: Hashable, Codable {
	case device(String)
	case part(String)
	/// One band: a family, and its colour in it.
	case band(family: String, colour: String)
	case system(String)
	case settings
	/// A screen within Settings, other than the Settings page itself.
	case settingsPage(SettingsScreen)
	case about
	/// The timeline of Apple's events.
	case events
	/// One event, past or predicted.
	case event(String)
	/// Every OS update's betas, by platform.
	case betas
	/// One OS update's betas, such as iOS 27.4.
	case betaTimeline(String)
	/// The glossary of Apple terms.
	case glossary
	/// One glossary term, with its definition on its own page.
	case glossaryTerm(String)
	/// Apple's executive team, Board of Directors and reporting hierarchy.
	case leadership
	/// One Apple executive or Board of Directors member.
	case leader(String)
	/// Apple's subscriptions.
	case services
	/// One subscription, with its plans.
	case service(String)
	/// Search across the whole catalogue.
	case search
	/// Stock wallpapers for devices and operating systems.
	case wallpapers
	/// The Environments built into visionOS.
	case environments
	/// One Environment, with its picture.
	case environment(String)
	/// The list of utilities.
	case utilities
	/// One utility, such as Identify.
	case utility(UtilityKind)
	/// A list of every part of one kind: chips, accessories or watch bands.
	case kind(Part.Kind)
	#if DEBUG
		case debug(DebugScreen)
		/// The list of debug screens.
		case debugList
	#endif
}

extension Route {
	/// Names a page within its stack, for what's remembered about it.
	nonisolated var pageName: String {
		switch self {
			case let .device(id): "device.\(id)"
			case let .part(id): "part.\(id)"
			case let .band(family, colour): "band.\(family)/\(colour)"
			case let .system(id): "system.\(id)"
			case .settings: "root.settings"
			case let .settingsPage(screen): "root.settings.\(screen.rawValue)"
			case .about: "root.about"
			case .events: "root.events"
			case let .event(id): "event.\(id)"
			case .betas: "root.betas"
			case let .betaTimeline(id): "betas.\(id)"
			case .glossary: "root.glossary"
			case let .glossaryTerm(id): "glossary.\(id)"
			case .leadership: "root.leadership"
			case let .leader(id): "leader.\(id)"
			case .services: "root.services"
			case let .service(id): "service.\(id)"
			case .wallpapers: "root.wallpapers"
			case .environments: "root.environments"
			case let .environment(id): "environment.\(id)"
			case .search: "root.search"
			case .utilities: "root.utilities"
			case let .utility(kind): "utility.\(kind.rawValue)"
			case let .kind(kind): "root.accessory.\(kind.rawValue)"
			#if DEBUG
				case let .debug(screen): "debug.\(screen.rawValue)"
				case .debugList: "root.debug"
			#endif
		}
	}
}

/// The two lists on the Collection screen.
nonisolated enum CollectionSection: String, Codable, CaseIterable, Identifiable {
	case owned, bookmarks

	var id: Self { self }
	var title: String {
		switch self {
			case .owned: String(localized: "My Devices")
			case .bookmarks: String(localized: "Bookmarks")
		}
	}

	var symbol: String {
		switch self {
			case .owned: "checkmark.seal"
			case .bookmarks: "bookmark"
		}
	}
}

/// A sheet that's up on a page, so it can be put back after a relaunch.
nonisolated struct OpenSheet: Codable, Hashable {
	/// The page it's on.
	var page: String
	/// What it's showing.
	var item: String
}

/// A screen the tab bar can show: a pinned tab, the recent tab, or anything in All.
nonisolated enum AppTab: Hashable, Codable, Identifiable {
	case devices, software, chips, collection, events, betas, settings, about, glossary, leadership, services, wallpapers, environments, utilities
	/// The bar's own button on the left. It's always there, so it can't be pinned and isn't listed in All.
	case search
	case accessory(Part.Kind)

	var id: Self { self }

	/// Stable name for saving pins and telling bar items apart.
	var identifier: String {
		switch self {
			case .devices: "devices"
			case .software: "software"
			case .chips: "chips"
			case .collection: "collection"
			case .events: "events"
			case .betas: "betas"
			case .settings: "settings"
			case .about: "about"
			case .glossary: "glossary"
			case .leadership: "leadership"
			case .services: "services"
			case .wallpapers: "wallpapers"
			case .environments: "environments"
			case .utilities: "utilities"
			case .search: "search"
			case let .accessory(kind): "accessory.\(kind.rawValue)"
		}
	}

	/// Pages that are only pictures are offered once those pictures are cleared.
	var isOffered: Bool {
		switch self {
			case .wallpapers: Cleared.section(.wallpapers)
			case .environments: Cleared.section(.environments)
			default: true
		}
	}

	init?(identifier: String) {
		if let simple = [AppTab.devices, .software, .chips, .collection, .events, .betas, .settings, .about, .glossary, .leadership, .services, .wallpapers, .environments, .utilities, .search].first(where: { $0.identifier == identifier }) {
			guard simple.isOffered else { return nil }
			self = simple
			return
		}
		let prefix = "accessory."
		guard identifier.hasPrefix(prefix), let kind = Part.Kind(savedName: String(identifier.dropFirst(prefix.count))) else { return nil }
		self = .accessory(kind.sidebarKind)
	}

	/// What the recent tabs show before anything is picked, in order of preference.
	/// There have to be enough to fill Recent however many of them are pinned.
	static let resting: [AppTab] = [.settings, .about, .chips, .software, .collection, .devices, .events]
}

/// One row of Recent in All: a tab, or the one list that was open in a tab that's a list of lists.
nonisolated enum RecentItem: Hashable, Codable, Identifiable {
	case tab(AppTab)
	case devices(DeviceCategory)
	case chips(Part.Kind)
	case collection(CollectionSection)

	var id: Self { self }

	/// The tab it opens in.
	var tab: AppTab {
		switch self {
			case let .tab(tab): tab
			case .devices: .devices
			case .chips: .chips
			case .collection: .collection
		}
	}
}

nonisolated enum SidebarDestination: Hashable, Codable {
	case category(DeviceCategory)
	case software
	case chips
	case accessory(Part.Kind)
	case collection(CollectionSection)
	case events
	case betas
	case glossary
	case leadership
	case services
	case wallpapers
	case environments
	case search
	case utilities
	/// In the sidebar on iPad. On the Mac these have windows of their own, and only links show them here.
	case settings
	case about
	#if DEBUG
		case debug
	#endif

	/// Where a page lived when it was under More, for a save from then.
	init?(formerlyUnderMore route: Route) {
		#if os(macOS)
			return nil
		#else
			switch route {
				case .settings, .settingsPage: self = .settings
				case .about: self = .about
				case .events, .event: self = .events
				case .betas, .betaTimeline: self = .betas
				case .glossary, .glossaryTerm: self = .glossary
				case .leadership, .leader: self = .leadership
				case .services, .service: self = .services
				case .wallpapers where Cleared.section(.wallpapers): self = .wallpapers
				case .environments where Cleared.section(.environments), .environment where Cleared.section(.environments): self = .environments
				case .utilities, .utility: self = .utilities
				#if DEBUG
					case .debug: self = .debug
				#endif
			default: return nil
			}
		#endif
	}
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
	static let maximumRecent = 4
	/// More than Recent shows, so there are still enough after some are pinned.
	private static let maximumPicks = 10
	/// Where you were when the app was last quit.
	private static let restored = Defaults[.navigation]
	/// What was last written to Defaults, so an unchanged save is skipped rather than encoded and written again.
	@ObservationIgnored private var lastSaved = Browser.restored

	/// The open tab. Saved on this device, as is everything here about where you are, so the app relaunches where you left it.
	var tab = Browser.restored.tab {
		didSet { saveNavigation() }
	}

	/// What each tab has pushed, oldest first. Saved alongside the tab.
	private var paths = Browser.restored.paths {
		didSet {
			for tab in Set(oldValue.keys).union(paths.keys) where oldValue[tab] != paths[tab] {
				forgetPages(in: tab.identifier, keeping: paths[tab] ?? [])
			}
			saveNavigation()
		}
	}

	/// What's typed into Search. Not saved.
	var searchText = ""

	/// Goes up each time something asks for the Search field to start typing. Not saved.
	var searchFocusRequests = 0

	/// Goes up each time something asks Search to run immediately without waiting for debounce. Not saved.
	var searchSubmitRequests = 0

	/// Which list the Collection screen shows.
	var collectionSection = Browser.restored.collection {
		didSet {
			if collectionSection != oldValue, tab == .collection { recordPick(of: .collection) }
			saveNavigation()
		}
	}

	/// Whether the All sheet is up.
	var showsAll = Browser.restored.showsAll {
		didSet { saveNavigation() }
	}

	var customisesAll = Browser.restored.customisesAll {
		didSet {
			saveNavigation()
			if !customisesAll { editingTab = nil }
		}
	}

	/// The bar tab Customise is editing. Not saved; cleared when Customise ends or the editor closes.
	var editingTab: AppTab? {
		didSet { if editingTab == nil { editingSlot = nil } }
	}

	/// The bar slot the editor is for. It stays the same when the tab in the slot changes.
	var editingSlot: Int?

	private(set) var openSheet = Browser.restored.sheet {
		didSet { saveNavigation() }
	}

	/// A utility the menu bar asked the Mac's Utilities window to show. The window clears it once it has.
	var requestedUtility: UtilityKind?

	/// A row in Settings or About that search asked to be shown. The page clears it once it has.
	var requestedRow: AppRow?

	/// The tab search asked the Mac's Settings window to show. The window clears it once it has.
	var requestedSettingsScreen: SettingsScreen?

	/// The finish last picked on each device's page, so its photo stays on it. Not saved.
	var shownFinishes: [String: String] = [:]

	/// Where the Events timeline was last scrolled to, so coming back to it finds the same place. Not saved.
	@ObservationIgnored var timelineRow: String?

	/// The tabs pinned to the bar, in order. Saved to iCloud with the other settings.
	var pinnedTabs: [AppTab] = Array(Defaults[.pinnedTabs].compactMap(AppTab.init(identifier:))
		// Two old kinds can now be one tab.
		.reduce(into: [AppTab]()) { if !$0.contains($1) { $0.append($1) } }
		.prefix(Browser.maximumPinned))
	{
		didSet { Defaults[.pinnedTabs] = pinnedTabs.map(\.identifier) }
	}

	/// The last few tabs and lists opened outside the pinned tabs, oldest first.
	private var picks = Browser.restored.picks {
		didSet { saveNavigation() }
	}

	/// The first rows of All: the newest picks that aren't pinned, newest first, filled out with the resting tabs
	/// until enough are picked.
	var recentItems: [RecentItem] {
		var recent: [RecentItem] = []
		for item in picks.reversed() + AppTab.resting.map(openItem) where !pinnedTabs.contains(item.tab) && !recent.contains(item) {
			recent.append(item)
			if recent.count == Self.maximumRecent { break }
		}
		return recent
	}

	/// What a tab is showing now: its open list, or the tab itself if it has no lists or shows several at once.
	private func openItem(in tab: AppTab) -> RecentItem {
		switch tab {
			case .devices: .devices(category)
			case .collection: .collection(collectionSection)
			case .chips: chipKinds.count == 1 ? chipKinds.first.map(RecentItem.chips) ?? .tab(tab) : .tab(tab)
			default: .tab(tab)
		}
	}

	/// Makes what a tab is showing the newest recent item, unless the tab is pinned.
	private func recordPick(of tab: AppTab) {
		guard !pinnedTabs.contains(tab) else { return }
		let item = openItem(in: tab)
		// Several chip classes at once is often just a step between two of them, so it gives way to the next one.
		picks.removeAll { $0 == item || $0 == .tab(tab) }
		picks.append(item)
		if picks.count > Self.maximumPicks { picks.removeFirst(picks.count - Self.maximumPicks) }
	}

	/// How far our bar reaches up from the bottom of the screen, beyond the home indicator. Every page gives it room
	/// through one bottom safe area bar, which is what gives the scroll edge effect under it. Set by the tab bar.
	var barRoom: CGFloat = 0

	/// What the bar shows, left to right, before the All button. The recent tabs aren't here: they're the first rows of All.
	var barTabs: [AppTab] { pinnedTabs }

	var sidebarSelection: SidebarDestination? = Browser.restored.sidebar ?? .category(Defaults[.deviceCategory]) {
		didSet {
			// Setting the same value again still calls this, so stop here rather than save and refresh for nothing.
			guard oldValue != sidebarSelection else { return }
			if case let .category(selected) = sidebarSelection { category = selected }
			if case let .collection(section) = sidebarSelection { collectionSection = section }
			saveNavigation()
		}
	}

	/// The device type last looked at, kept while other screens are open.
	private(set) var category = Defaults[.deviceCategory] {
		didSet {
			guard category != oldValue else { return }
			Defaults[.deviceCategory] = category
			if tab == .devices { recordPick(of: .devices) }
		}
	}

	var detailSelection = Browser.restored.detail {
		didSet {
			if oldValue != detailSelection { forgetPages(in: "window", keeping: detailSelection.map { [$0] } ?? []) }
			// Each sidebar item keeps the page last open in it, so coming back to it finds that page again.
			if let detailSelection {
				detailByDestination[sidebarSelection ?? .category(category)] = detailSelection
			}
			saveNavigation()
		}
	}

	/// The page last open under each sidebar item, so switching away from a list and back returns to the same page.
	private var detailByDestination = Browser.restored.details {
		didSet { saveNavigation() }
	}

	private var searchByCategory = Browser.restored.searches {
		didSet { saveNavigation() }
	}

	private var compareSearchByCategory = Browser.restored.compareSearches {
		didSet { saveNavigation() }
	}

	func search(for category: DeviceCategory) -> String {
		searchByCategory[category] ?? ""
	}

	func searchBinding(for category: DeviceCategory) -> Binding<String> {
		Binding(
			get: { self.searchByCategory[category] ?? "" },
			set: { self.searchByCategory[category] = $0.isEmpty ? nil : $0 }
		)
	}

	func compareSearch(for category: DeviceCategory) -> String {
		compareSearchByCategory[category] ?? ""
	}

	func compareSearchBinding(for category: DeviceCategory) -> Binding<String> {
		Binding(
			get: { self.compareSearchByCategory[category] ?? "" },
			set: { self.compareSearchByCategory[category] = $0.isEmpty ? nil : $0 }
		)
	}

	/// The product families to show. Empty shows them all.
	var families = Browser.restored.families {
		didSet { saveNavigation() }
	}

	/// The chip classes the Chips list shows. Empty shows them all. Saved with the navigation.
	var chipKinds = Browser.restored.chipKinds {
		didSet {
			if chipKinds != oldValue, tab == .chips { recordPick(of: .chips) }
			saveNavigation()
		}
	}

	/// The platforms the Software list shows. Empty shows them all. Saved with the navigation.
	var platforms = Browser.restored.platforms {
		didSet { saveNavigation() }
	}

	/// The chip classes the Chips list is showing, in its order.
	var visibleChipKinds: [Part.Kind] {
		chipKinds.isEmpty ? Part.Kind.chipKinds : Part.Kind.chipKinds.filter(chipKinds.contains)
	}

	/// Whether a system is in the Software list.
	func isShown(_ system: OperatingSystem) -> Bool {
		platforms.isEmpty || platforms.contains(system.platform)
	}

	var sortOrder = [SpecComparator(rowID: Browser.restored.sortRow, order: Browser.restored.sortAscending ? .forward : .reverse)] {
		didSet { saveNavigation() }
	}

	private(set) var comparedIDsByCategory = Browser.restored.compared {
		didSet { saveNavigation() }
	}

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
		var saved = SavedNavigation()
		saved.tab = tab
		saved.paths = paths
		saved.picks = picks
		saved.sidebar = sidebarSelection
		saved.detail = detailSelection
		saved.details = detailByDestination
		saved.collection = collectionSection
		saved.showsAll = showsAll
		saved.customisesAll = customisesAll
		saved.sheet = openSheet
		saved.searches = searchByCategory
		saved.compareSearches = compareSearchByCategory
		saved.families = families
		saved.chipKinds = chipKinds
		saved.platforms = platforms
		saved.sortRow = sortOrder.first?.rowID ?? "released"
		saved.sortAscending = sortOrder.first?.order == .forward
		saved.compared = comparedIDsByCategory
		// Most changes repeat what's already saved.
		guard saved != lastSaved else { return }
		lastSaved = saved
		Defaults[.navigation] = saved
	}

	/// Records the sheet showing on a page, or with nothing, that the page's sheet has gone.
	func setSheet(_ item: String?, on page: String) {
		if let item {
			openSheet = OpenSheet(page: page, item: item)
		} else if openSheet?.page == page {
			openSheet = nil
		}
	}

	/// Drops what's remembered about pages that have left a stack. `root.` pages are never dropped.
	private func forgetPages(in scope: String, keeping routes: [Route]) {
		let kept = Set(routes.map(\.pageName))
		func isGone(_ page: String) -> Bool {
			guard page.hasPrefix(scope + "/") else { return false }
			let name = String(page.dropFirst(scope.count + 1))
			return !name.hasPrefix("root.") && !kept.contains(name)
		}
	}

	/// Opens one of the Collection screen's lists, from anywhere.
	func showCollection(_ section: CollectionSection) {
		collectionSection = section
		if case .collection = sidebarSelection { sidebarSelection = .collection(section) }
		paths[.collection] = nil
		choose(.collection)
	}

	/// Opens one of the Devices tab's categories from anywhere.
	func showDevices(_ category: DeviceCategory) {
		sidebarSelection = .category(category)
		paths[.devices] = nil
		choose(.devices)
	}

	/// Opens the Chips tab showing one class of chip, from anywhere.
	func showChips(_ kind: Part.Kind) {
		chipKinds = [kind]
		paths[.chips] = nil
		choose(.chips)
	}

	/// Opens a tab the user picked from All, and makes it the recent tab unless it's pinned.
	func choose(_ choice: AppTab) {
		recordPick(of: choice)
		if tab != choice { tab = choice }
	}

	/// Shows a tab as you move around the app. A tab that isn't in the bar becomes the recent tab.
	func reveal(_ destination: AppTab) {
		// Search has its own button, so it never takes the recent tab's place.
		if destination == .search || barTabs.contains(destination) {
			if tab != destination { tab = destination }
		} else {
			choose(destination)
		}
	}

	/// Puts a tab into a pinned slot, in place of the one there. A tab that's already pinned can't go in twice.
	func replacePin(at index: Int, with choice: AppTab) {
		guard pinnedTabs.indices.contains(index), !pinnedTabs.contains(choice) else { return }
		let replaced = pinnedTabs[index]
		pinnedTabs[index] = choice
		// If the open tab was the one replaced, it stays open as the recent tab.
		if tab == replaced { choose(replaced) }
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

	/// Opens a sidebar item along with the page that goes beside its list. Both change together, so the window
	/// is only drawn once.
	func select(_ destination: SidebarDestination, in catalogue: Catalogue, library: SavedLibrary) {
		show(BrowseLocation(destination: destination, route: detail(for: destination, in: catalogue, library: library)))
	}

	/// The page to show beside a list: the one that's open if it's in the list, otherwise the first.
	func detail(for destination: SidebarDestination, in catalogue: Catalogue, library: SavedLibrary) -> Route? {
		if let remembered = detailByDestination[destination],
		   isListed(remembered, in: destination, catalogue: catalogue, library: library)
		{
			return remembered
		}
		if let detailSelection, isListed(detailSelection, in: destination, catalogue: catalogue, library: library) {
			return detailSelection
		}
		switch destination {
			case let .category(category):
				return results(in: catalogue, category: category).first.map { .device($0.id) }
			case .software:
				return catalogue.systems.first(where: isShown).map { .system($0.id) }
			case .chips:
				return visibleChipKinds.lazy.flatMap { catalogue.parts($0) }.first.map { .part($0.id) }
			case let .accessory(kind):
				return catalogue.listedParts(kind).first.map { .part($0.id) }
			case let .collection(section):
				return library.devices(in: section, of: catalogue).first.map { .device($0.id) }
					?? library.accessories(in: section, of: catalogue).first.map { .part($0.id) }
					?? library.bands(in: section, of: catalogue).first.map(\.route)
			case .events:
				return .events
			case .betas:
				return .betas
			case .glossary:
				return .glossary
			case .leadership:
				return .leadership
			case .services:
				return .services
			case .wallpapers:
				return .wallpapers
			case .environments:
				return .environments
			case .search:
				return .search
			case .utilities:
				return .utility(.identify)
			case .settings:
				return .settings
			case .about:
				return .about
			#if DEBUG
				case .debug:
					return .debug(.dimensionDiagrams)
			#endif
		}
	}

	func isListed(_ route: Route, in destination: SidebarDestination, catalogue: Catalogue, library: SavedLibrary) -> Bool {
		switch (destination, route) {
			case let (.category(category), .device(id)):
				return catalogue.device(id)?.category == category.rawValue
			case let (.software, .system(id)):
				return catalogue.system(id).map(isShown) == true
			case let (.chips, .part(id)):
				return catalogue.parts[id].map { visibleChipKinds.contains($0.type) } == true
			case let (.accessory(kind), .part(id)):
				return catalogue.parts[id]?.type.sidebarKind == kind
			case let (.accessory(kind), .band(family, colour)):
				return kind == .band && catalogue.band(colour, in: family) != nil
			case let (.collection(section), .device(id)):
				guard let device = catalogue.device(id) else { return false }
				return library.contains(device, in: section, currentDeviceID: catalogue.currentDevice?.id)
			case let (.collection(section), .part(id)):
				return catalogue.parts[id].map { library.contains($0, in: section) } == true
			case let (.collection(section), .band(family, colour)):
				return catalogue.band(colour, in: family).map { library.contains($0, in: section) } == true
			#if DEBUG
				case (.debug, .debug):
					return true
			#endif
			case (.utilities, .utility), (.settings, .settings), (.settings, .settingsPage), (.about, .about):
				return true
			case (.events, .events), (.events, .event), (.betas, .betas), (.betas, .betaTimeline), (.glossary, .glossary), (.glossary, .glossaryTerm), (.leadership, .leadership), (.leadership, .leader), (.services, .services), (.services, .service), (.wallpapers, .wallpapers), (.environments, .environments), (.environments, .environment), (.search, .search):
				return true
			default:
				return false
		}
	}

	/// Puts a route in the detail column in place of what's there, and moves the sidebar to the
	/// column it belongs to.
	func open(_ route: Route, in catalogue: Catalogue) {
		// Table and compare fill the window, so a device's page needs the list to open beside.
		if case .device = route, Defaults[.devicesMode] != .list { Defaults[.devicesMode] = .list }
		// The list of utilities is the column beside them, so a utility opens with it.
		var route = route
		if route == .utilities { route = detailByDestination[.utilities] ?? .utility(.identify) }
		#if DEBUG
			if route == .debugList { route = detailByDestination[.debug] ?? .debug(.dimensionDiagrams) }
		#endif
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
				let column: SidebarDestination = Part.Kind.chipKinds.contains(part.type) ? .chips : .accessory(part.type.sidebarKind)
				return current == column ? nil : column
			case .band:
				return current == .accessory(.band) ? nil : .accessory(.band)
			case .events, .event:
				return current == .events ? nil : .events
			case .betas, .betaTimeline:
				return current == .betas ? nil : .betas
			case .glossary, .glossaryTerm:
				return current == .glossary ? nil : .glossary
			case .leadership, .leader:
				return current == .leadership ? nil : .leadership
			case .services, .service:
				return current == .services ? nil : .services
			case .wallpapers:
				return current == .wallpapers ? nil : .wallpapers
			case .environments, .environment:
				return current == .environments ? nil : .environments
			case .search:
				return current == .search ? nil : .search
			case .settings, .settingsPage:
				return current == .settings ? nil : .settings
			case .about:
				return current == .about ? nil : .about
			case .utilities, .utility:
				return current == .utilities ? nil : .utilities
			#if DEBUG
				case .debug, .debugList:
					return current == .debug ? nil : .debug
			#endif
			case let .kind(kind):
				let column: SidebarDestination = Part.Kind.chipKinds.contains(kind) ? .chips : .accessory(kind.sidebarKind)
				return current == column ? nil : column
		}
	}

	var isFiltering: Bool { !families.isEmpty }

	func clearFilters() {
		families = []
	}

	/// What a list of devices depends on, besides the catalogue.
	private struct ResultsKey: Hashable {
		let category: DeviceCategory
		let families: Set<String>
		let search: String
		let sortOrder: [SpecComparator]
	}

	/// The last list, since the list column, the page beside it and the sidebar all ask for the same one.
	@ObservationIgnored private var lastResults: (catalogue: Catalogue, key: ResultsKey, devices: [Device])?

	func results(in catalogue: Catalogue, category: DeviceCategory) -> [Device] {
		let query = search(for: category)
		let key = ResultsKey(
			category: category,
			families: families,
			search: query,
			sortOrder: sortOrder
		)
		if let lastResults, lastResults.catalogue === catalogue, lastResults.key == key { return lastResults.devices }
		let devices = sortedResults(in: catalogue, category: category, query: query)
		lastResults = (catalogue, key, devices)
		return devices
	}

	private func sortedResults(in catalogue: Catalogue, category: DeviceCategory, query: String) -> [Device] {
		let filtered = catalogue.devices(in: category).filter { device in
			families.isEmpty || families.contains(device.family)
		}
		let scores = DeviceSearch.scores(for: filtered, query: query, in: catalogue)
		let matched = scores.map { scores in filtered.filter { scores[$0.id] != nil } } ?? filtered

		return matched.sorted { left, right in
			if let scores,
			   let leftScore = scores[left.id],
			   let rightScore = scores[right.id],
			   leftScore != rightScore
			{
				return leftScore > rightScore
			}
			for comparator in sortOrder {
				let result = comparator.compare(left, right)
				if result != .orderedSame { return result == .orderedAscending }
			}
			return left.name.localizedStandardCompare(right.name) == .orderedAscending
		}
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

	/// Shows these devices side by side on the Compare screen. They have to be one kind of device, and at most `maximumCompared`.
	func compare(_ devices: [Device]) {
		guard let category = devices.first?.deviceCategory else { return }
		clearCompared(for: category)
		for device in devices.prefix(Self.maximumCompared) where device.category == category.rawValue && !isCompared(device) {
			toggleCompared(device)
		}
		showDevices(category)
		Defaults[.devicesMode] = .compare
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
