import SwiftUI

/// A screen within Settings. On iPhone and iPad `general` is the Settings page itself; on the Mac these are the Settings window's tabs.
nonisolated enum SettingsScreen: String, Codable, Hashable, CaseIterable, Identifiable, Sendable {
	case general, notifications, downloads, lists

	var id: Self { self }

	var title: String {
		switch self {
			case .general: String(localized: "General")
			case .notifications: String(localized: "Notifications")
			case .downloads: String(localized: "Downloads")
			case .lists: String(localized: "Lists")
		}
	}

	var symbol: String {
		switch self {
			case .general: "gearshape"
			case .notifications: "bell"
			case .downloads: "square.and.arrow.down"
			case .lists: "list.bullet"
		}
	}
}

/// One row in Settings or About that search can scroll to and highlight.
nonisolated enum AppRow: Hashable, Sendable {
	case region, units, advancedSpecs, haptics, clearBookmarks, imageSize, combineVariants
	case eventReminders, eventReminder(EventReminderOffset), liveActivities
	case productRelease(ReleaseReminderOffset), availability(ReleaseReminderOffset)
	case osPlatform(BetaTimeline.Platform), osLevel, leadershipChanges
	case download(String), storage
	case version, privacyPolicy, sources

	/// The Settings screen the row is on, or `nil` for a row on About.
	var screen: SettingsScreen? {
		switch self {
			case .region, .units, .advancedSpecs, .haptics, .clearBookmarks: .general
			case .imageSize, .combineVariants: .lists
			case .eventReminders, .eventReminder, .liveActivities, .productRelease, .availability, .osPlatform, .osLevel, .leadershipChanges: .notifications
			case .download, .storage: .downloads
			case .version, .privacyPolicy, .sources: nil
		}
	}
}

/// A place in the app that search can open.
nonisolated struct AppPage: Identifiable, Hashable, Sendable {
	enum Destination: Hashable, Sendable {
		/// A page with a place of its own in All.
		case tab(AppTab)
		case devices(DeviceCategory)
		case compare
		case chipKind(Part.Kind)
		case collection(CollectionSection)
		case utility(UtilityKind)
		case settings(SettingsScreen)
		/// A row in Settings or About.
		case row(AppRow)
	}

	enum Icon: Hashable, Sendable {
		case symbol(String)
		case tab(AppTab)
		case kind(Part.Kind)
	}

	let id: String
	let title: String
	let icon: Icon
	/// Where it lives, such as "Settings › Notifications".
	let detail: String
	let keywords: [String]
	/// Off for titles so ordinary, such as "iOS" or "Now", that they mustn't go above the catalogue's results.
	var canLead = true
	let destination: Destination
}

extension AppPage {
	/// Every place search can open on this platform.
	@MainActor static func all(in catalogue: Catalogue) -> [AppPage] {
		topLevel(in: catalogue) + utilities + settings + about
	}

	/// Keywords are written as one comma separated string, so each language can have its own list.
	private static func words(_ list: String) -> [String] {
		list.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
	}

	@MainActor private static func topLevel(in catalogue: Catalogue) -> [AppPage] {
		var pages = DeviceCategory.allCases.map { category in
			AppPage(id: "devices.\(category.rawValue)", title: category.title, icon: .symbol(category.symbol), detail: String(localized: "Devices"), keywords: [], destination: .devices(category))
		}
		pages.append(AppPage(id: "compare", title: String(localized: "Compare"), icon: .symbol("square.split.2x1"), detail: String(localized: "Devices"), keywords: words(String(localized: "comparison, side by side, versus")), destination: .compare))

		let groups = MenuGroup.all(in: catalogue)
		func group(_ kind: MenuGroup.Kind) -> String {
			groups.first { $0.kind == kind }?.title ?? ""
		}
		func tab(_ tab: AppTab, in kind: MenuGroup.Kind, keywords: String = "") -> AppPage {
			AppPage(id: tab.identifier, title: tab.title, icon: .tab(tab), detail: group(kind), keywords: words(keywords), destination: .tab(tab))
		}
		let chips = AppTab.chips.title
		pages.append(tab(.software, in: .software, keywords: String(localized: "operating systems, iOS versions")))
		pages.append(tab(.chips, in: .chips, keywords: String(localized: "processors, silicon, SoC")))
		pages += Part.Kind.chipKinds.filter { $0 != .chip }.map { kind in
			AppPage(id: "chips.\(kind.rawValue)", title: kind.title, icon: .kind(kind), detail: chips, keywords: [], destination: .chipKind(kind))
		}
		pages.append(tab(.accessory(.legacy), in: .devices))
		pages += Part.Kind.visibleAccessoryKinds(in: catalogue).map { kind in
			tab(.accessory(kind), in: .accessories, keywords: kind == .band ? String(localized: "bands, straps") : "")
		}
		pages += CollectionSection.allCases.map { section in
			AppPage(id: "collection.\(section.rawValue)", title: section.title, icon: .symbol(section.symbol), detail: group(.yours), keywords: words(section == .owned ? String(localized: "collection, owned") : String(localized: "collection, saved, favourites")), destination: .collection(section))
		}

		pages.append(tab(.events, in: .apple, keywords: String(localized: "keynotes, WWDC")))
		pages.append(tab(.betas, in: .software, keywords: String(localized: "betas, release candidates")))
		pages.append(tab(.glossary, in: .apple, keywords: String(localized: "definitions, terms, dictionary")))
		pages.append(tab(.leadership, in: .apple, keywords: String(localized: "executives, board of directors, CEO")))
		pages.append(tab(.services, in: .apple, keywords: String(localized: "subscriptions")))
		pages.append(tab(.wallpapers, in: .software, keywords: String(localized: "backgrounds")))
		pages.append(tab(.environments, in: .software, keywords: String(localized: "visionOS environments")))
		pages.append(tab(.utilities, in: .utilities, keywords: String(localized: "tools")))
		pages.append(tab(.settings, in: .yours, keywords: String(localized: "preferences, options")))
		pages.append(tab(.about, in: .yours, keywords: String(localized: "credits, version, acknowledgements, trademarks")))
		return pages.filter { page in
			if case let .tab(tab) = page.destination { tab.isOffered } else { true }
		}
	}

	private static var utilities: [AppPage] {
		UtilityKind.allCases.map { kind in
			let keywords = switch kind {
				case .identify: String(localized: "model number, identifier")
				case .colourBrowser: String(localized: "color, colors, colours, finishes")
				case .benchmarks: String(localized: "Geekbench, Pomology Score, performance")
				case .chargerCheck: String(localized: "charging, adapter")
				case .repairCosts: String(localized: "repairs, AppleCare, battery replacement, screen replacement")
				case .actualSize: String(localized: "true size, ruler")
				default: ""
			}
			return AppPage(id: "utility.\(kind.rawValue)", title: kind.title, icon: .symbol(kind.symbol), detail: String(localized: "Utilities"), keywords: words(keywords), destination: .utility(kind))
		}
	}

	@MainActor private static var settings: [AppPage] {
		let root = AppTab.settings.title
		func path(_ parts: String...) -> String {
			([root] + parts).joined(separator: " › ")
		}
		#if os(macOS)
			let general = path(SettingsScreen.general.title)
			var pages = [AppPage(id: "settings.general", title: SettingsScreen.general.title, icon: .symbol(SettingsScreen.general.symbol), detail: root, keywords: [], destination: .settings(.general))]
		#else
			let general = root
			var pages: [AppPage] = []
		#endif

		let screenKeywords: [SettingsScreen: String] = [
			.notifications: String(localized: "alerts, reminders, push"),
			.downloads: String(localized: "storage, offline, download"),
			.lists: String(localized: "rows, list appearance"),
		]
		for screen in SettingsScreen.allCases where screen != .general {
			pages.append(AppPage(id: "settings.\(screen.rawValue)", title: screen.title, icon: .symbol(screen.symbol), detail: root, keywords: words(screenKeywords[screen] ?? ""), destination: .settings(screen)))
		}

		func row(_ row: AppRow, _ title: String, _ symbol: String, in detail: String, keywords: String = "", canLead: Bool = true, id: String? = nil) -> AppPage {
			AppPage(id: "row.\(id ?? String(describing: row))", title: title, icon: .symbol(symbol), detail: detail, keywords: words(keywords), canLead: canLead, destination: .row(row))
		}

		pages.append(row(.region, String(localized: "Prices and Dates"), "globe", in: general, keywords: String(localized: "currency, country, region")))
		pages.append(row(.units, String(localized: "Units"), "ruler", in: general, keywords: String(localized: "metric, imperial, inches, millimetres, measurements")))
		pages.append(row(.advancedSpecs, String(localized: "Show Advanced Specs"), "list.bullet.indent", in: general, keywords: String(localized: "advanced, detailed specs")))
		#if os(iOS)
			pages.append(row(.haptics, String(localized: "Haptics"), "iphone.radiowaves.left.and.right", in: root, keywords: String(localized: "vibration, vibrate, feel")))
		#endif
		pages.append(row(.clearBookmarks, String(localized: "Clear Bookmarks"), "bookmark.slash", in: general, keywords: String(localized: "delete bookmarks, remove bookmarks, reset")))

		let lists = path(SettingsScreen.lists.title)
		pages.append(row(.imageSize, String(localized: "Image Size"), "photo", in: lists, keywords: String(localized: "large images, thumbnails")))
		pages.append(row(.combineVariants, String(localized: "Combine Variants"), "square.stack", in: lists, keywords: String(localized: "group models, variants")))

		let bell = SettingsScreen.notifications.symbol
		let notifications = path(SettingsScreen.notifications.title)
		let events = path(SettingsScreen.notifications.title, AppTab.events.title)
		pages.append(row(.eventReminders, AppTab.events.title, bell, in: notifications, canLead: false, id: "section.events"))
		pages.append(row(.eventReminders, String(localized: "Event Reminders"), bell, in: events))
		let reminders = path(SettingsScreen.notifications.title, String(localized: "Event Reminders"))
		pages += EventReminderOffset.allCases.map { row(.eventReminder($0), $0.title, bell, in: reminders, canLead: false) }
		#if os(iOS)
			pages.append(row(.liveActivities, String(localized: "Live Activities"), bell, in: events))
		#endif

		let releases = String(localized: "Product Releases")
		pages.append(row(.productRelease(.oneDay), releases, bell, in: notifications, keywords: String(localized: "press releases"), id: "section.releases"))
		pages += ReleaseReminderOffset.allCases.map { row(.productRelease($0), $0.title, bell, in: path(SettingsScreen.notifications.title, releases), canLead: false) }
		let availability = String(localized: "Device Availability")
		pages.append(row(.availability(.oneDay), availability, bell, in: notifications, id: "section.availability"))
		pages += ReleaseReminderOffset.allCases.map { row(.availability($0), $0.title, bell, in: path(SettingsScreen.notifications.title, availability), canLead: false) }

		let systems = String(localized: "OS Releases & Betas")
		if let first = BetaTimeline.Platform.allCases.first {
			pages.append(row(.osPlatform(first), systems, bell, in: notifications, keywords: String(localized: "software updates, beta alerts"), id: "section.systems"))
		}
		let systemsPath = path(SettingsScreen.notifications.title, systems)
		pages += BetaTimeline.Platform.allCases.map { row(.osPlatform($0), $0.rawValue, bell, in: systemsPath, canLead: false) }
		pages.append(row(.osLevel, String(localized: "Notify For"), bell, in: systemsPath, keywords: String(localized: "public betas, developer betas")))
		pages.append(row(.leadershipChanges, AppTab.leadership.title, bell, in: notifications, canLead: false, id: "section.leadership"))
		pages.append(row(.leadershipChanges, String(localized: "Leadership Changes"), bell, in: path(SettingsScreen.notifications.title, AppTab.leadership.title)))

		let downloads = path(SettingsScreen.downloads.title)
		pages += CatalogueStore.shared.downloadItems.map {
			row(.download($0.id), $0.title, SettingsScreen.downloads.symbol, in: downloads, canLead: false)
		}
		pages.append(row(.storage, String(localized: "Downloaded Content"), "internaldrive", in: downloads, keywords: String(localized: "storage, space used")))
		return pages
	}

	private static var about: [AppPage] {
		let detail = String(localized: "About")
		func row(_ row: AppRow, _ title: String, _ symbol: String, keywords: String) -> AppPage {
			AppPage(id: "row.\(String(describing: row))", title: title, icon: .symbol(symbol), detail: detail, keywords: words(keywords), destination: .row(row))
		}
		return [
			row(.version, String(localized: "Version"), "number", keywords: String(localized: "build, app version")),
			row(.privacyPolicy, String(localized: "Privacy Policy"), "hand.raised", keywords: String(localized: "privacy, data")),
			row(.sources, String(localized: "Sources"), "link", keywords: String(localized: "cited sources, references, attribution")),
		]
	}
}

extension Browser {
	/// Shows a page where it normally lives. The Mac's Settings, About and Utilities windows are opened by the view that asks.
	func open(_ page: AppPage.Destination, in catalogue: Catalogue, isWide: Bool) {
		switch page {
			case let .tab(tab):
				if tab == .chips { chipKinds = [] }
				reveal(tab)
				path(for: tab).wrappedValue = []
				// A wide window also needs telling which page goes in its detail column.
				if isWide, let route = tab.pageRoute { open(route, in: catalogue) }
			case let .devices(category):
				showDevices(category)
			case .compare:
				open(DeepLink.compare([]), in: catalogue)
			case let .chipKind(kind):
				showChips(kind)
			case let .collection(section):
				showCollection(section)
				if isWide { sidebarSelection = .collection(section) }
			case let .utility(kind):
				reveal(.utilities)
				path(for: .utilities).wrappedValue = [.utility(kind)]
				if isWide { open(Route.utility(kind), in: catalogue) }
			case let .settings(screen):
				reveal(.settings)
				path(for: .settings).wrappedValue = screen == .general ? [] : [.settingsPage(screen)]
				if isWide { open(screen == .general ? Route.settings : .settingsPage(screen), in: catalogue) }
			case let .row(row):
				requestedRow = row
				if let screen = row.screen {
					open(.settings(screen), in: catalogue, isWide: isWide)
				} else {
					open(.tab(.about), in: catalogue, isWide: isWide)
				}
		}
	}
}

private extension AppTab {
	/// The route for a tab that a wide window shows in its detail column.
	var pageRoute: Route? {
		switch self {
			case .events: .events
			case .betas: .betas
			case .settings: .settings
			case .about: .about
			case .glossary: .glossary
			case .leadership: .leadership
			case .services: .services
			case .wallpapers: .wallpapers
			case .environments: .environments
			case .utilities: .utilities
			default: nil
		}
	}
}
