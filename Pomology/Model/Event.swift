import Foundation

/// How Apple announced something: a presentation, or press releases only.
nonisolated enum EventFormat: String, Codable, Hashable, Sendable {
	case keynote, release

	var title: String {
		switch self {
			case .keynote: String(localized: "Keynote")
			case .release: String(localized: "Press Release")
		}
	}
}

/// Something Apple has already announced, from `Data/Events/Past`.
nonisolated struct PastEvent: Decodable, Hashable, Identifiable, Sendable {
	/// A one-off announcement that isn't a device or an OS, or one of a system's features.
	struct Highlight: Decodable, Hashable, Sendable {
		let title: String
		let description: String
		let symbol: String
		let evidence: [Evidence]
	}

	/// Apple's invitation artwork.
	struct Invite: Decodable, Hashable, Sendable {
		let asset: String
	}

	/// Apple's own uploads of the presentation, or someone else's when Apple published none.
	struct WatchLinks: Decodable, Hashable, Sendable {
		let youtube: URL?
		let appleTV: URL?
		let podcasts: URL?
		/// Not Apple's upload, so always label it as unofficial.
		var youtubeUnofficial: URL?
	}

	let id: String
	let title: String
	/// Apple's own name for it, when it had one.
	let name: Spec?
	let format: EventFormat
	/// The first day, in Australia, as `yyyy-MM-dd`.
	let date: Spec
	let summary: String
	let devices: [String]
	let systems: [String]
	let highlights: [Highlight]
	let invite: Invite?
	let icon: Invite?
	let watch: WatchLinks?
	let sources: [String: Source]

	var day: String { date.value.string ?? "" }
}

/// A prediction written by hand, from `Data/Events/Upcoming`. It's accurate to the month at best.
nonisolated struct UpcomingEvent: Decodable, Hashable, Identifiable, Sendable {
	struct Product: Decodable, Hashable, Sendable {
		let name: String
		let category: String
		/// The catalogue device it's expected to replace.
		let replaces: String?
		let note: String?
	}

	struct Highlight: Decodable, Hashable, Sendable {
		let title: String
		let description: String?
		let symbol: String?
	}

	let id: String
	let title: String
	/// `yyyy-MM`, or `yyyy-Q1`, `yyyy-H1` or `yyyy` when only the quarter, half or year is expected.
	let date: String
	let format: EventFormat?
	let summary: String?
	let products: [Product]?
	let highlights: [Highlight]?
}

/// An Apple event that Apple has officially confirmed for a specific date and time, from `Data/Events/Confirmed`.
/// While the event is happening (between `startsAt` and `endsAt`, or when `live?.isLive == true`), it is shown as live.
nonisolated struct ConfirmedEvent: Decodable, Hashable, Identifiable, Sendable {
	/// The current phase of a confirmed event at a point in time.
	enum Phase: String, Codable, Hashable, Sendable {
		case scheduled
		case live
		case ended
	}

	/// A timestamped announcement made while the event is live.
	struct Announcement: Decodable, Hashable, Sendable {
		/// ISO 8601 timestamp when announced.
		let time: String
		let title: String
		let detail: String?
		let symbol: String?

		var date: Date? {
			Self.parseISO8601(time)
		}

		private static func parseISO8601(_ value: String) -> Date? {
			try? Date(value, strategy: .iso8601)
		}
	}

	/// Optional live coverage state while the event is happening.
	struct LiveState: Decodable, Hashable, Sendable {
		/// Explicitly marks the event as live (overrides the automatic `startsAt`/`endsAt` window).
		let isLive: Bool?
		let status: String?
		let headline: String?
		let announcements: [Announcement]?
	}

	let id: String
	let title: String
	/// Apple's own name or tagline for it, when it has one.
	let name: Spec?
	let format: EventFormat
	/// The event day, in Australia, as `yyyy-MM-dd`.
	let date: Spec
	/// ISO 8601 timestamp when the event begins (e.g. `2027-09-09T17:00:00Z`).
	let startsAt: String
	/// Optional ISO 8601 timestamp when the event ends.
	let endsAt: String?
	let location: String?
	let summary: String
	let invite: PastEvent.Invite?
	let icon: PastEvent.Invite?
	let watch: PastEvent.WatchLinks?
	let products: [UpcomingEvent.Product]?
	let highlights: [UpcomingEvent.Highlight]?
	let live: LiveState?
	let sources: [String: Source]

	var day: String { date.value.string ?? "" }

	var startDate: Date? {
		try? Date(startsAt, strategy: .iso8601)
	}

	var endDate: Date? {
		if let endsAt, let parsed = try? Date(endsAt, strategy: .iso8601) {
			return parsed
		}
		guard let startDate else { return nil }
		let defaultDuration: TimeInterval = format == .keynote ? 7200 : 3600
		return startDate.addingTimeInterval(defaultDuration)
	}

	func phase(at now: Date = .now) -> Phase {
		if live?.isLive == true { return .live }
		guard let start = startDate else { return .scheduled }
		if now < start { return .scheduled }
		if let end = endDate, now >= end { return .ended }
		return .live
	}

	func isLive(at now: Date = .now) -> Bool {
		phase(at: now) == .live
	}

	func hasEnded(at now: Date = .now) -> Bool {
		phase(at: now) == .ended
	}
}
