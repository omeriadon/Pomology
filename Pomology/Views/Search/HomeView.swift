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
			case event(PastEvent)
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

	/// Where one platform's betas are up to: the newest one out, and the next one to come.
	struct PlatformBetas: Identifiable {
		struct Entry {
			let timeline: BetaTimeline
			let build: BetaTimeline.Build

			var text: String {
				"\(timeline.version) \(build.title), \(build.dateText)"
			}
		}

		let id: BetaTimeline.Platform
		let latest: Entry?
		let next: Entry?
	}

	/// How many upcoming events the hub shows, so it never reaches years ahead.
	static let eventLimit = 3
	var throwback: Throwback?
	/// Every platform with a beta out or coming, in the platforms' usual order.
	var betas: [PlatformBetas] = []
	/// The next few events, confirmed ones first, then predictions soonest first.
	var events: [TimelineEvent] = []
	/// The newest Apple event that has already happened and has devices.
	var latestEvent: PastEvent?
	/// Every device launched at `latestEvent`.
	var latestDevices: [Device] = []
	var announced: [Device] = []
	var term: GlossaryTerm?

	var hasPredictions: Bool {
		events.contains(where: \.isPredicted)
	}

	/// Whether a `yyyy-MM-dd` date has arrived, so it's out already and not coming soon.
	private static func isOut(_ date: String?, on today: String) -> Bool {
		guard let date, !date.isEmpty else { return false }
		return date <= today
	}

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

	init(in catalogue: Catalogue, on date: Date = .now) {
		let today = Self.dayKey(date)
		throwback = Self.pickThrowback(in: catalogue, today: today)

		betas = BetaTimeline.Platform.allCases.compactMap { platform in
			let timelines = catalogue.betaTimelines.filter { $0.platform == platform }
			let latest = timelines
				.compactMap { timeline in
					timeline.builds
						.last { !$0.isPredicted && $0.stage != .release }
						.map { PlatformBetas.Entry(timeline: timeline, build: $0) }
				}
				.max { $0.build.date < $1.build.date }
			let next = timelines
				.compactMap { timeline in
					timeline.builds.first(where: \.isPredicted).map { PlatformBetas.Entry(timeline: timeline, build: $0) }
				}
				.min { (UpcomingTiming.index($0.build.date) ?? Int.max) < (UpcomingTiming.index($1.build.date) ?? Int.max) }
			return latest == nil && next == nil ? nil : PlatformBetas(id: platform, latest: latest, next: next)
		}

		let confirmed = catalogue.confirmedEvents
			.filter { !$0.hasEnded(at: date) }
			.sorted { ($0.startDate ?? .distantFuture) < ($1.startDate ?? .distantFuture) }
			.map(TimelineEvent.confirmed)
		let predicted = UpcomingTiming.coming(in: catalogue).map(TimelineEvent.upcoming)
		events = Array((confirmed + predicted).prefix(Self.eventLimit))

		let launched = catalogue.events
			.filter { Self.isOut($0.day, on: today) }
			.sorted { $0.day > $1.day }
			.map { (event: $0, devices: catalogue.devices(at: $0)) }
		if let latest = launched.first(where: { !$0.devices.isEmpty }) {
			latestEvent = latest.event
			latestDevices = latest.devices
		}

		announced = catalogue.devices.filter { catalogue.status(of: $0, on: date) == .comingSoon }

		if let list = catalogue.wordOfTheDay, !list.terms.isEmpty, let days = Self.days(since: list.start, until: date) {
			// Walk on from today's place past any name that isn't in the glossary, so a stale list still shows a term.
			let count = list.terms.count
			let index = ((days % count) + count) % count
			term = (0 ..< count).lazy.compactMap { catalogue.glossaryTerm(list.terms[(index + $0) % count]) }.first
		}
	}

	/// How many days after `start` the date falls, counting the person's calendar days. Negative before the start.
	private static func days(since start: String, until date: Date) -> Int? {
		let parts = start.split(separator: "-").compactMap { Int($0) }
		let calendar = Calendar.current
		guard parts.count == 3, let first = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { return nil }
		return calendar.dateComponents([.day], from: first, to: calendar.startOfDay(for: date)).day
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
				found.append(Throwback(id: "event.\(event.id)", title: event.title, verb: "Held", years: years, route: .event(event.id), art: .event(event)))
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
