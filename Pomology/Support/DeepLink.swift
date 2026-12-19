import Defaults
import Foundation
import SwiftUI

/// A `pomology://` link, such as the ones the widgets and controls open.
///
/// - `pomology://search` opens the device list, where the search field is.
/// - `pomology://compare` opens Compare.
/// - `pomology://identify` opens the Identify utility.
/// - `pomology://events`, `pomology://event/<id>`, `pomology://betas` and `pomology://beta/<id>` open those pages.
nonisolated enum DeepLink: Equatable {
	case search
	case compare
	case identify
	case events
	case event(String)
	case betas
	case betaTimeline(String)

	static let scheme = "pomology"

	init?(_ url: URL) {
		guard url.scheme == Self.scheme, let host = url.host() else { return nil }
		let id = url.pathComponents.dropFirst().first
		switch (host, id) {
			case ("search", _): self = .search
			case ("compare", _): self = .compare
			case ("identify", _): self = .identify
			case ("events", _): self = .events
			case let ("event", id?): self = .event(id)
			case ("betas", _): self = .betas
			case let ("beta", id?): self = .betaTimeline(id)
			default: return nil
		}
	}
}

extension Browser {
	/// Shows what a link points at. A page that no longer exists opens its list instead.
	func open(_ link: DeepLink, in catalogue: Catalogue) {
		switch link {
			case .identify:
				reveal(.utilities)
				path(for: .utilities).wrappedValue = [.utility(.identify)]
				open(Route.utility(.identify), in: catalogue)
			case .search:
				Defaults[.devicesMode] = .list
				showDevices(category)
			case .compare:
				Defaults[.devicesMode] = .compare
				showDevices(category)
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
		}
	}
}
