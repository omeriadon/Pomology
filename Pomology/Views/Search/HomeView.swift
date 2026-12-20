import SwiftUI

/// The inputs the hub is worked out from. It is worked out again when these change, not when the page redraws.
struct HomeKey: Equatable {
	let day: String
	let devices: Int
	let events: Int
	let terms: Int
}

/// The picks for today, read from the catalogue.
struct HomeContent {
	struct Throwback {
		enum Art {
			case device(Device)
			case system(OperatingSystem)
			case event
			case beta(BetaTimeline)
		}

		let id: String
		let title: String
		/// What happened on the day, such as "Released".
		let verb: String
		let years: Int
		let route: Route
		let art: Art

		var yearsAgoText: String {
			years == 1 ? "1 year ago" : "\(years) years ago"
		}
	}

	struct UpcomingEventItem: Identifiable {
		let id: String
		let title: String
		let detail: String
		let isPredicted: Bool
	}

	var throwback: Throwback?
	var betas: [BetaTimeline] = []
	var events: [UpcomingEventItem] = []
	var announced: [Device] = []
	var term: GlossaryTerm?

	/// Today's date in the person's calendar, such as `2026-12-20`.
	static func dayKey(_ date: Date = .now) -> String {
		let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
		return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
	}

	/// The same number for the same text on every launch, which `hashValue` isn't.
	private static func stableHash(_ text: String) -> Int {
		var hash: UInt64 = 14_695_981_039_346_656_037
		for byte in text.utf8 {
			hash = (hash ^ UInt64(byte)) &* 1_099_511_628_211
		}
		return Int(hash % UInt64(Int.max))
	}

	/// The next build still to come, such as "Next: Beta 2, Q1 2027".
	static func nextStep(of timeline: BetaTimeline) -> String? {
		timeline.builds.first(where: \.isPredicted).map { "Next: \($0.title), \($0.dateText)" }
	}

	init(in catalogue: Catalogue, on date: Date = .now) {
		let today = Self.dayKey(date)
		throwback = Self.pickThrowback(in: catalogue, today: today)

		betas = catalogue.betaTimelines.filter(\.isPredicted)

		let confirmed = catalogue.confirmedEvents
			.filter { !$0.hasEnded(at: date) }
			.map { UpcomingEventItem(id: $0.id, title: $0.title, detail: CatalogueDates.title($0.day), isPredicted: false) }
		let predicted = UpcomingTiming.coming(in: catalogue)
			.map { UpcomingEventItem(id: $0.id, title: $0.title, detail: "\(CatalogueDates.title($0.date)), predicted", isPredicted: true) }
		events = confirmed + predicted

		announced = catalogue.devices.filter { catalogue.status(of: $0, on: date) == .comingSoon }

		let terms = catalogue.glossary.flatMap(\.terms)
		if !terms.isEmpty {
			term = terms[Self.stableHash("glossary \(today)") % terms.count]
		}
	}

	/// One real date from an earlier year that falls on today's day and month, chosen by the day.
	private static func pickThrowback(in catalogue: Catalogue, today: String) -> Throwback? {
		let parts = today.split(separator: "-")
		guard parts.count == 3, let thisYear = Int(parts[0]) else { return nil }
		let monthAndDay = "\(parts[1])-\(parts[2])"

		func years(_ text: String?) -> Int? {
			guard let text else { return nil }
			let pieces = text.split(separator: "-")
			guard pieces.count == 3, monthAndDay == "\(pieces[1])-\(pieces[2])", let year = Int(pieces[0]), year < thisYear else { return nil }
			return thisYear - year
		}

		var found: [Throwback] = []
		for device in catalogue.devices {
			if let years = years(device.released) {
				found.append(Throwback(id: "device.\(device.id)", title: device.name, verb: "Released", years: years, route: .device(device.id), art: .device(device)))
			}
		}
		for event in catalogue.events {
			if let years = years(event.day) {
				found.append(Throwback(id: "event.\(event.id)", title: event.title, verb: "Held", years: years, route: .event(event.id), art: .event))
			}
		}
		for system in catalogue.systems {
			if let years = years(system.released.value.string) {
				found.append(Throwback(id: "system.\(system.id)", title: system.title, verb: "Released", years: years, route: .system(system.id), art: .system(system)))
			}
		}
		for timeline in catalogue.betaTimelines {
			for build in timeline.builds where !build.isPredicted {
				if let years = years(build.date) {
					found.append(Throwback(id: "beta.\(timeline.id).\(build.id)", title: "\(timeline.title) \(build.title)", verb: "Released", years: years, route: .betaTimeline(timeline.id), art: .beta(timeline)))
				}
			}
		}
		guard !found.isEmpty else { return nil }
		found.sort { $0.id < $1.id }
		return found[stableHash("throwback \(today)") % found.count]
	}
}
