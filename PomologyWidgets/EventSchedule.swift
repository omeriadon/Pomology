import Foundation

/// When an event is, as precisely as the catalogue knows. An announced event has a day; a prediction may only have a month or less.
nonisolated struct EventDate: Hashable, Sendable {
	enum Precision: Hashable, Sendable {
		case day, month, quarter(Int), half(Int), year
	}

	let precision: Precision
	/// The first day it could be.
	let start: Date
	/// The last day it could be, at the start of that day.
	let end: Date

	var isExact: Bool { precision == .day }

	/// Reads `yyyy-MM-dd`, `yyyy-MM`, `yyyy-Q1`, `yyyy-H1` or `yyyy`.
	init?(_ text: String, calendar: Calendar = .current) {
		let parts = text.split(separator: "-").map(String.init)
		guard let year = parts.first.flatMap({ Int($0) }) else { return nil }
		func day(_ year: Int, _ month: Int, _ day: Int = 1) -> Date? {
			calendar.date(from: DateComponents(year: year, month: month, day: day))
		}
		func lastDay(ofMonth month: Int, in year: Int) -> Date? {
			day(year, month).flatMap { calendar.range(of: .day, in: .month, for: $0)?.upperBound }.flatMap { day(year, month, $0 - 1) }
		}
		switch parts.count {
			case 1:
				guard let start = day(year, 1), let end = day(year, 12, 31) else { return nil }
				(precision, self.start, self.end) = (.year, start, end)
			case 2:
				let part = parts[1].uppercased()
				if part.hasPrefix("Q"), let quarter = Int(part.dropFirst()), (1 ... 4).contains(quarter) {
					guard let start = day(year, quarter * 3 - 2), let end = lastDay(ofMonth: quarter * 3, in: year) else { return nil }
					(precision, self.start, self.end) = (.quarter(quarter), start, end)
				} else if part.hasPrefix("H"), let half = Int(part.dropFirst()), (1 ... 2).contains(half) {
					guard let start = day(year, half * 6 - 5), let end = lastDay(ofMonth: half * 6, in: year) else { return nil }
					(precision, self.start, self.end) = (.half(half), start, end)
				} else if let month = Int(part), (1 ... 12).contains(month) {
					guard let start = day(year, month), let end = lastDay(ofMonth: month, in: year) else { return nil }
					(precision, self.start, self.end) = (.month, start, end)
				} else {
					return nil
				}
			case 3:
				guard let month = Int(parts[1]), let dayNumber = Int(parts[2]), let date = day(year, month, dayNumber) else { return nil }
				(precision, start, end) = (.day, date, date)
			default:
				return nil
		}
	}

	/// What to say in place of a countdown, such as "September" or "Q1 2027". The year is left off when it's this one.
	func expectedText(now: Date, calendar: Calendar = .current) -> String {
		let thisYear = calendar.component(.year, from: now)
		let year = calendar.component(.year, from: start)
		let suffix = year == thisYear ? "" : " \(year)"
		switch precision {
			case .day:
				return start.formatted(.dateTime.day().month(.wide))
			case .month:
				return start.formatted(.dateTime.month(.wide)) + suffix
			case let .quarter(quarter):
				return "Q\(quarter) \(year)"
			case let .half(half):
				return "H\(half) \(year)"
			case .year:
				return String(year)
		}
	}
}

/// One event, announced or expected, in the form the widgets show.
nonisolated struct EventSummary: Hashable, Identifiable, Sendable {
	struct Product: Hashable, Sendable {
		let name: String
		/// The catalogue device whose photo stands in for it. For an expected product, that's the one it replaces.
		let deviceID: String?
	}

	let id: String
	let title: String
	let date: EventDate
	let isUpcoming: Bool
	let isConfirmed: Bool
	let startsAt: Date?
	let endsAt: Date?
	let isLiveOverride: Bool
	/// The invite artwork, which upcoming events usually don't have yet.
	let inviteAsset: String?
	/// An SF Symbol for the artwork that stands in when there's no invite.
	let symbol: String
	let products: [Product]

	private static let defaultSymbol = "applelogo"

	init(placeholder title: String, date: EventDate) {
		id = "placeholder"
		self.title = title
		self.date = date
		isUpcoming = true
		isConfirmed = false
		startsAt = nil
		endsAt = nil
		isLiveOverride = false
		inviteAsset = nil
		symbol = Self.defaultSymbol
		products = []
	}

	init?(_ event: PastEvent) {
		guard let date = EventDate(event.day) else { return nil }
		id = event.id
		title = event.title
		self.date = date
		isUpcoming = false
		isConfirmed = false
		startsAt = nil
		endsAt = nil
		isLiveOverride = false
		inviteAsset = event.invite?.asset
		symbol = event.highlights.first?.symbol ?? Self.defaultSymbol
		products = event.devices.map { Product(name: $0, deviceID: $0) }
	}

	init?(_ event: ConfirmedEvent) {
		guard let date = EventDate(event.day) else { return nil }
		id = event.id
		title = event.title
		self.date = date
		isUpcoming = true
		isConfirmed = true
		startsAt = event.startDate
		endsAt = event.endDate
		isLiveOverride = event.live?.isLive == true
		inviteAsset = event.invite?.asset
		symbol = event.highlights?.compactMap(\.symbol).first ?? Self.defaultSymbol
		products = (event.products ?? []).map { Product(name: $0.name, deviceID: $0.replaces) }
	}

	init?(_ event: UpcomingEvent) {
		guard let date = EventDate(event.date) else { return nil }
		id = event.id
		title = event.title
		self.date = date
		isUpcoming = true
		isConfirmed = false
		startsAt = nil
		endsAt = nil
		isLiveOverride = false
		inviteAsset = nil
		symbol = event.highlights?.compactMap(\.symbol).first ?? Self.defaultSymbol
		products = (event.products ?? []).map { Product(name: $0.name, deviceID: $0.replaces) }
	}

	func isLive(at now: Date) -> Bool {
		if isLiveOverride { return true }
		guard isConfirmed, let startsAt else { return false }
		if now < startsAt { return false }
		if let endsAt, now >= endsAt { return false }
		return true
	}
}

/// What the Next Event widget says at one moment.
nonisolated enum EventPhase: Hashable, Sendable {
	/// Currently happening live.
	case live
	/// Days to go, for an event with a day.
	case countdown(days: Int)
	case today
	/// For the two days after an announcement.
	case justAnnounced
	/// Only a month or vaguer is known, so there's no countdown.
	case expected(String)
}

nonisolated struct EventMoment: Hashable, Sendable {
	let event: EventSummary
	let phase: EventPhase
}

nonisolated enum EventSchedule {
	/// How many days out the Lock Screen gauge starts to fill.
	static let gaugeDays = 60
	/// How long after its day an announcement is still news.
	static let justAnnouncedDays = 2

	/// The event to show at `now`: one that is live right now, was just announced or is today, otherwise the next one to come.
	static func moment(in events: [EventSummary], at now: Date, calendar: Calendar = .current) -> EventMoment? {
		if let live = events.first(where: { $0.isLive(at: now) }) {
			return EventMoment(event: live, phase: .live)
		}

		let today = calendar.startOfDay(for: now)
		func days(to date: Date) -> Int {
			calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: date)).day ?? 0
		}

		let recent = events
			.filter { $0.date.isExact && (-justAnnouncedDays ... 0).contains(days(to: $0.date.start)) }
			.max { $0.date.start < $1.date.start }
		if let recent {
			return EventMoment(event: recent, phase: days(to: recent.date.start) == 0 ? .today : .justAnnounced)
		}

		// The soonest to be over comes first, and a narrower guess beats a wider one that ends the same day.
		let next = events
			.filter { days(to: $0.date.end) >= 0 }
			.sorted { ($0.date.end, $1.date.start) < ($1.date.end, $0.date.start) }
			.first
		guard let next else { return nil }
		if next.date.isExact {
			let remaining = days(to: next.date.start)
			return EventMoment(event: next, phase: remaining == 0 ? .today : .countdown(days: remaining))
		}
		return EventMoment(event: next, phase: .expected(next.date.expectedText(now: now, calendar: calendar)))
	}

	/// The start of each of the next few days after `now`, when the answer can change.
	static func midnights(after now: Date, count: Int, calendar: Calendar = .current) -> [Date] {
		let today = calendar.startOfDay(for: now)
		return (1 ... count).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
	}
}
