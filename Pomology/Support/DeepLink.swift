import Defaults
import Foundation
import SwiftUI

/// A `pomology://` link, such as the ones the widgets and controls open, and the ones people share from a page.
///
/// - `pomology://home` opens the hub that Search shows before anything is typed.
/// - `pomology://search` opens Search, which covers the whole catalogue.
/// - `pomology://devices/<category>` opens a device category, such as `iphone`.
/// - `pomology://device/<id>`, `pomology://part/<id>` and `pomology://system/<id>` open a device, a chip or accessory, or an operating system.
/// - `pomology://software`, `pomology://chips` and `pomology://kind/<kind>` open those lists, and `kind` is an accessory's kind.
/// - `pomology://compare` opens Compare. `pomology://compare/<id>/<id>` also puts those devices side by side.
/// - `pomology://events`, `pomology://event/<id>`, `pomology://betas` and `pomology://beta/<id>` open those pages.
/// - `pomology://glossary` and `pomology://glossary/<id>` open the glossary and one of its terms.
/// - `pomology://services` and `pomology://services/<id>` open the subscriptions and one of them.
/// - `pomology://wallpapers`, `pomology://environments`, `pomology://utilities` and `pomology://utility/<kind>` open those pages. `pomology://identify` opens Identify.
nonisolated enum DeepLink: Equatable {
	/// Search with nothing typed, which shows the hub.
	case home
	case search
	/// A device category's list.
	case category(DeviceCategory)
	/// Compare, with these devices side by side. Empty just opens Compare.
	case compare([String])
	case device(String)
	case part(String)
	case system(String)
	case software
	case chips
	/// A list of one kind of accessory.
	case kind(Part.Kind)
	case events
	case event(String)
	case betas
	case betaTimeline(String)
	case glossary
	case glossaryTerm(String)
	case leadership
	case leader(String)
	case services
	case service(String)
	case wallpapers
	case environments
	case environment(String)
	case utilities
	case utility(UtilityKind)

	static let scheme = "pomology"

	init?(_ url: URL) {
		guard url.scheme == Self.scheme, let host = url.host() else { return nil }
		let parts = url.pathComponents.dropFirst().filter { !$0.isEmpty }
		let id = parts.first
		switch (host, id) {
			case ("home", _): self = .home
			case ("search", _): self = .search
			case let ("devices", id?):
				guard let category = DeviceCategory(rawValue: id) else { return nil }
				self = .category(category)
			case ("compare", _): self = .compare(Array(parts))
			case let ("device", id?): self = .device(id)
			case let ("part", id?): self = .part(id)
			case let ("system", id?): self = .system(id)
			case ("software", _): self = .software
			case ("chips", _): self = .chips
			case let ("kind", id?):
				guard let kind = Part.Kind(savedName: id) else { return nil }
				self = .kind(kind)
			case ("events", _): self = .events
			case let ("event", id?): self = .event(id)
			case ("betas", _): self = .betas
			case let ("beta", id?): self = .betaTimeline(id)
			case ("glossary", _): self = .glossary
			case let ("glossary", id?): self = .glossaryTerm(id)
			case ("leadership", nil): self = .leadership
			case let ("leadership", id?): self = .leader(id)
			case ("services", nil): self = .services
			case let ("services", id?): self = .service(id)
			case ("wallpapers", _) where !Cleared.section(.wallpapers), ("environments", _) where !Cleared.section(.environments): return nil
			case ("wallpapers", _): self = .wallpapers
			case ("environments", nil): self = .environments
			case let ("environments", id?): self = .environment(id)
			case ("utilities", _): self = .utilities
			case ("identify", _): self = .utility(.identify)
			case let ("utility", id?):
				guard let kind = UtilityKind(rawValue: id) else { return nil }
				self = .utility(kind)
			default: return nil
		}
	}

	/// The link that opens this, to put in a message or a note. Its IDs are plain words, so they need no escaping.
	var url: URL {
		let (host, parts): (String, [String]) = switch self {
			case .home: ("home", [])
			case .search: ("search", [])
			case let .category(category): ("devices", [category.rawValue])
			case let .compare(ids): ("compare", ids)
			case let .device(id): ("device", [id])
			case let .part(id): ("part", [id])
			case let .system(id): ("system", [id])
			case .software: ("software", [])
			case .chips: ("chips", [])
			case let .kind(kind): ("kind", [kind.rawValue])
			case .events: ("events", [])
			case let .event(id): ("event", [id])
			case .betas: ("betas", [])
			case let .betaTimeline(id): ("beta", [id])
			case .glossary: ("glossary", [])
			case let .glossaryTerm(id): ("glossary", [id])
			case .leadership: ("leadership", [])
			case let .leader(id): ("leadership", [id])
			case .services: ("services", [])
			case let .service(id): ("services", [id])
			case .wallpapers: ("wallpapers", [])
			case .environments: ("environments", [])
			case let .environment(id): ("environments", [id])
			case .utilities: ("utilities", [])
			case let .utility(kind): ("utility", [kind.rawValue])
		}
		var components = URLComponents()
		components.scheme = Self.scheme
		components.host = host
		components.path = parts.map { "/\($0)" }.joined()
		return components.url ?? URL(string: "\(Self.scheme)://\(host)")!
	}
}

extension Browser {
	/// Shows what a link points at. A page that no longer exists opens its list instead.
	func open(_ link: DeepLink, in catalogue: Catalogue) {
		switch link {
			case .home:
				searchText = ""
				reveal(.search)
				open(Route.search, in: catalogue)
			case .search:
				reveal(.search)
				open(Route.search, in: catalogue)
				searchFocusRequests += 1
			case let .category(deviceCategory):
				showDevices(deviceCategory)
			case let .compare(ids):
				let devices = ids.compactMap(catalogue.device)
				if devices.isEmpty {
					Defaults[.devicesMode] = .compare
					showDevices(category)
				} else {
					compare(devices)
				}
			case let .device(id):
				guard let device = catalogue.device(id), let deviceCategory = device.deviceCategory else { return }
				showDevices(deviceCategory)
				path(for: .devices).wrappedValue = [.device(id)]
				open(Route.device(id), in: catalogue)
			case let .part(id):
				guard let part = catalogue.parts[id] else { return }
				if Part.Kind.chipKinds.contains(part.type) {
					showChips(part.type)
					path(for: .chips).wrappedValue = [.part(id)]
				} else {
					let tab = AppTab.accessory(part.type.sidebarKind)
					reveal(tab)
					path(for: tab).wrappedValue = [.part(id)]
				}
				open(Route.part(id), in: catalogue)
			case let .system(id):
				guard catalogue.system(id) != nil else { return }
				reveal(.software)
				path(for: .software).wrappedValue = [.system(id)]
				open(Route.system(id), in: catalogue)
			case .software:
				reveal(.software)
			case .chips:
				reveal(.chips)
			case let .kind(kind):
				if Part.Kind.chipKinds.contains(kind) {
					showChips(kind)
				} else {
					reveal(.accessory(kind.sidebarKind))
				}
			case .events:
				reveal(.events)
			case let .event(id):
				reveal(.events)
				if catalogue.event(id) != nil || catalogue.confirmedEvent(id) != nil || catalogue.upcomingEvent(id) != nil {
					path(for: .events).wrappedValue = [.event(id)]
					open(Route.event(id), in: catalogue)
				}
			case .betas:
				reveal(.betas)
			case let .betaTimeline(id):
				reveal(.betas)
				if catalogue.betaTimeline(id) != nil {
					path(for: .betas).wrappedValue = [.betaTimeline(id)]
					open(Route.betaTimeline(id), in: catalogue)
				}
			case .glossary:
				reveal(.glossary)
			case let .glossaryTerm(id):
				reveal(.glossary)
				if catalogue.glossaryTerm(id) != nil {
					path(for: .glossary).wrappedValue = [.glossaryTerm(id)]
					open(Route.glossaryTerm(id), in: catalogue)
				}
			case .leadership:
				reveal(.leadership)
			case let .leader(id):
				reveal(.leadership)
				if catalogue.leader(id) != nil {
					path(for: .leadership).wrappedValue = [.leader(id)]
					open(Route.leader(id), in: catalogue)
				}
			case .services:
				reveal(.services)
			case let .service(id):
				reveal(.services)
				if catalogue.service(id) != nil {
					path(for: .services).wrappedValue = [.service(id)]
					open(Route.service(id), in: catalogue)
				}
			case .wallpapers:
				reveal(.wallpapers)
			case .environments:
				reveal(.environments)
			case let .environment(id):
				reveal(.environments)
				if catalogue.environment(id) != nil {
					path(for: .environments).wrappedValue = [.environment(id)]
					open(Route.environment(id), in: catalogue)
				}
			case .utilities:
				reveal(.utilities)
			case let .utility(kind):
				reveal(.utilities)
				path(for: .utilities).wrappedValue = [.utility(kind)]
				open(Route.utility(kind), in: catalogue)
		}
	}
}
