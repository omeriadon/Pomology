import Foundation

/// How Apple announced something: a presentation, or press releases only.
nonisolated enum EventFormat: String, Decodable, Hashable, Sendable {
	case keynote, release

	var title: String {
		switch self {
			case .keynote: "Keynote"
			case .release: "Press Release"
		}
	}
}

/// Something Apple has already announced, from `Data/Events/Past`.
nonisolated struct PastEvent: Decodable, Hashable, Identifiable, Sendable {
	/// A one-off announcement that isn't a device or an OS.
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

	/// Apple's own uploads of the presentation.
	struct WatchLinks: Decodable, Hashable, Sendable {
		let youtube: URL?
		let appleTV: URL?
		let podcasts: URL?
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
