import SwiftUI

/// One thing listed in All, the sidebar and the Go menu.
nonisolated enum MenuPlace: Hashable, Identifiable {
	/// A tab, or one list in a tab.
	case item(RecentItem)
	/// One utility, opened with the list of utilities behind it.
	case utility(UtilityKind)
	/// The list of every utility.
	case utilities

	var id: Self { self }

	/// The tab it opens in.
	var tab: AppTab {
		switch self {
			case let .item(item): item.tab
			case .utility, .utilities: .utilities
		}
	}

	/// The tab whose pin marks this place. A list in a tab is marked on its group's header instead.
	var pinnableTab: AppTab? {
		switch self {
			case let .item(.tab(tab)): tab
			case .utilities: .utilities
			default: nil
		}
	}
}

@MainActor extension MenuPlace {
	/// The name in a group, where the group's header already says part of it.
	var title: String {
		switch self {
			case .item(.tab(.software)): String(localized: "Systems")
			case .item(.tab(.events)): String(localized: "Events")
			case .item(.tab(.leadership)): String(localized: "Leadership")
			case .item(.tab(.accessory(.remote))): String(localized: "TV Remotes")
			case .item(.chips(.wireless)): String(localized: "Wireless", comment: "Short for wireless chips")
			case .item(.chips(.ultraWideband)): String(localized: "Ultra Wideband", comment: "Short for Ultra Wideband chips")
			default: fullTitle
		}
	}

	/// The name on its own.
	var fullTitle: String {
		switch self {
			case let .item(item):
				switch item {
					case let .tab(tab): tab.title
					case let .devices(category): category.title
					case let .chips(kind): kind.title
					case let .collection(list): list.title
				}
			case let .utility(kind): kind.title
			case .utilities: AppTab.utilities.title
		}
	}

	@ViewBuilder func icon(in catalogue: Catalogue) -> some View {
		switch self {
			case let .item(item):
				switch item {
					case let .tab(tab): tab.icon(in: catalogue)
					case let .devices(category): Image(systemName: category.symbol)
					case let .chips(kind): Image(systemName: kind.symbol)
					case let .collection(list): Image(systemName: list.symbol)
				}
			case let .utility(kind): Image(systemName: kind.symbol)
			case .utilities: Image(systemName: AppTab.utilities.symbol(in: catalogue))
		}
	}
}

/// A named group of places. All, Customise, the sidebar and the Go menu all list these, in this order.
struct MenuGroup: Identifiable {
	enum Kind: CaseIterable {
		case devices, accessories, software, chips, apple, utilities, yours
	}

	let kind: Kind
	let places: [MenuPlace]

	var id: Kind { kind }

	var title: String {
		switch kind {
			case .devices: String(localized: "Devices")
			case .accessories: String(localized: "Accessories")
			case .software: String(localized: "Software")
			case .chips: String(localized: "Chips")
			case .apple: String(localized: "Apple", comment: "Heading over Apple Events, Leadership, Services and Glossary")
			case .utilities: String(localized: "Utilities")
			case .yours: String(localized: "Yours", comment: "Heading over your devices, bookmarks and the app's own pages")
		}
	}

	/// The tabs its places open in, each once. These are what Customise can pin.
	var tabs: [AppTab] {
		places.map(\.tab).reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
	}

	@MainActor static func all(in catalogue: Catalogue) -> [MenuGroup] {
		Kind.allCases.map { MenuGroup(kind: $0, places: places(in: $0, of: catalogue)) }
	}

	@MainActor private static func places(in kind: Kind, of catalogue: Catalogue) -> [MenuPlace] {
		func tabs(_ tabs: [AppTab]) -> [MenuPlace] {
			tabs.map { .item(.tab($0)) }
		}
		switch kind {
			case .devices:
				return DeviceCategory.allCases.map { .item(.devices($0)) } + tabs([.accessory(.legacy)])
			case .accessories:
				return tabs(Part.Kind.visibleAccessoryKinds(in: catalogue).map(AppTab.accessory))
			case .software:
				return tabs([.software, .betas, .wallpapers, .environments].filter(\.isOffered))
			case .chips:
				let kinds = Part.Kind.chipKinds.filter { !catalogue.parts($0).isEmpty }
				// Before anything is downloaded there's still a way to the Chips page.
				return (kinds.isEmpty ? [.chip] : kinds).map { .item(.chips($0)) }
			case .apple:
				return tabs([.events, .leadership, .services, .glossary])
			case .utilities:
				return [.utility(.identify), .utility(.specFinder), .utility(.specHistory), .utilities]
			case .yours:
				return CollectionSection.allCases.map { .item(.collection($0)) } + tabs([.settings, .about])
		}
	}
}
