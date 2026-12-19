import Foundation

/// A calendar month, which is as precise as the timeline gets.
nonisolated struct EventMonth: Hashable, Comparable, Sendable {
	/// Months since year zero, so neighbouring months are neighbouring numbers.
	let index: Int

	var year: Int { index / 12 }
	var month: Int { index % 12 + 1 }

	init(index: Int) {
		self.index = index
	}

	init(year: Int, month: Int) {
		index = year * 12 + month - 1
	}

	/// Reads the start of `yyyy-MM` or `yyyy-MM-dd`.
	init?(_ text: String) {
		let parts = text.split(separator: "-")
		guard parts.count >= 2, let year = Int(parts[0]), let month = Int(parts[1]), (1 ... 12).contains(month) else { return nil }
		self.init(year: year, month: month)
	}

	static var current: EventMonth {
		let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: .now)
		return EventMonth(year: parts.year ?? 2000, month: parts.month ?? 1)
	}

	static func < (lhs: EventMonth, rhs: EventMonth) -> Bool {
		lhs.index < rhs.index
	}

	/// The middle of the month, in GMT, so formatting it can't slip into a neighbour.
	private var middle: Date {
		var calendar = Calendar(identifier: .gregorian)
		calendar.timeZone = .gmt
		return calendar.date(from: DateComponents(year: year, month: month, day: 15)) ?? .distantPast
	}

	/// Such as "March 2027".
	var title: String { middle.formatted(Date.FormatStyle(timeZone: .gmt).month(.wide).year()) }
	/// Such as "Mar".
	var shortName: String { middle.formatted(Date.FormatStyle(timeZone: .gmt).month(.abbreviated)) }
	/// Such as "M".
	var initial: String { middle.formatted(Date.FormatStyle(timeZone: .gmt).month(.narrow)) }
}

/// When a prediction is expected: a month, or a quarter, half or whole year when that's as close as it gets.
nonisolated enum PredictedDate: Hashable, Sendable {
	case month(EventMonth)
	case quarter(year: Int, number: Int)
	case half(year: Int, number: Int)
	case year(Int)

	/// Reads `yyyy-MM`, `yyyy-Q1` to `yyyy-Q4`, `yyyy-H1`, `yyyy-H2` or `yyyy`.
	init?(_ text: String) {
		let parts = text.split(separator: "-")
		guard let year = parts.first.flatMap({ Int($0) }) else { return nil }
		switch parts.count {
			case 1:
				self = .year(year)
			case 2:
				let part = parts[1]
				if part.hasPrefix("Q"), let number = Int(part.dropFirst()), (1 ... 4).contains(number) {
					self = .quarter(year: year, number: number)
				} else if part.hasPrefix("H"), let number = Int(part.dropFirst()), (1 ... 2).contains(number) {
					self = .half(year: year, number: number)
				} else if let month = EventMonth(text) {
					self = .month(month)
				} else {
					return nil
				}
			default:
				return nil
		}
	}

	/// The first month it could be.
	var first: EventMonth {
		switch self {
			case let .month(month): month
			case let .quarter(year, number): EventMonth(year: year, month: number * 3 - 2)
			case let .half(year, number): EventMonth(year: year, month: number * 6 - 5)
			case let .year(year): EventMonth(year: year, month: 1)
		}
	}

	/// The last month it could be, which is where the timeline puts it.
	var last: EventMonth {
		switch self {
			case let .month(month): month
			case let .quarter(year, number): EventMonth(year: year, month: number * 3)
			case let .half(year, number): EventMonth(year: year, month: number * 6)
			case let .year(year): EventMonth(year: year, month: 12)
		}
	}

	/// Such as "March 2027", "Q1 2027", "H1 2027" or "2027".
	var title: String {
		switch self {
			case let .month(month): month.title
			case let .quarter(year, number): "Q\(number) \(year)"
			case let .half(year, number): "H\(number) \(year)"
			case let .year(year): String(year)
		}
	}

	/// Such as "Mar", "Q1", "H1" or "Year", short enough for the rail.
	var shortName: String {
		switch self {
			case let .month(month): month.shortName
			case let .quarter(_, number): "Q\(number)"
			case let .half(_, number): "H\(number)"
			case .year: "Year"
		}
	}
}

extension UpcomingEvent {
	/// The date read for the timeline. It lives here, not with the model, so the catalogue check can build the model alone.
	nonisolated var expected: PredictedDate? { PredictedDate(date) }
}

/// A date from the catalogue, such as "13 Sep 2017". The catalogue's dates have no time zone.
nonisolated func eventDayTitle(_ day: String) -> String {
	guard let date = try? Date(day, strategy: .iso8601.year().month().day()) else { return day }
	return date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, timeZone: .gmt))
}

/// A past, confirmed or predicted event, as the timeline lists it.
nonisolated enum TimelineEvent: Identifiable, Hashable, Sendable {
	case past(PastEvent)
	case confirmed(ConfirmedEvent)
	case upcoming(UpcomingEvent)

	var id: String {
		switch self {
			case let .past(event): event.id
			case let .confirmed(event): event.id
			case let .upcoming(event): event.id
		}
	}

	var month: EventMonth? {
		switch self {
			case let .past(event): EventMonth(event.day)
			case let .confirmed(event): EventMonth(event.day)
			case let .upcoming(event): event.expected?.last
		}
	}

	/// A prediction that's only known to a quarter, half or year.
	var span: PredictedDate? {
		guard case let .upcoming(event) = self, let expected = event.expected else { return nil }
		if case .month = expected {
			return nil
		}
		return expected
	}

	var isPredicted: Bool {
		if case .upcoming = self { true } else { false }
	}

	var isConfirmed: Bool {
		if case .confirmed = self { true } else { false }
	}

	func isLive(at now: Date = .now) -> Bool {
		if case let .confirmed(event) = self { event.isLive(at: now) } else { false }
	}

	var format: EventFormat? {
		switch self {
			case let .past(event): event.format
			case let .confirmed(event): event.format
			case let .upcoming(event): event.format
		}
	}
}

/// One row of the timeline, newest at the top.
nonisolated struct TimelineRow: Identifiable, Hashable, Sendable {
	enum Kind: Hashable, Sendable {
		case year
		case events([TimelineEvent])
		/// A month with nothing in it, kept small.
		case quiet
		case today
		/// Stands where predictions would be when there are none.
		case noPredictions
	}

	static let todayID = "today"

	let id: String
	let month: EventMonth
	let kind: Kind
	/// Set on a row of predictions that are only known to a quarter, half or year. The row sits at the span's last month.
	var span: PredictedDate?

	/// Every month from the newest to the oldest. Today splits the current month: live, confirmed and predicted above, the past below.
	static func rows(past: [PastEvent], confirmed: [ConfirmedEvent] = [], upcoming: [UpcomingEvent], today: EventMonth, now: Date = .now) -> [TimelineRow] {
		let liveConfirmed = confirmed.filter { $0.isLive(at: now) }
		let liveIDs = Set(liveConfirmed.map(\.id))
		let nonLiveConfirmed = confirmed.filter { !liveIDs.contains($0.id) }
		let events = past.map(TimelineEvent.past) + nonLiveConfirmed.map(TimelineEvent.confirmed) + upcoming.map(TimelineEvent.upcoming)
		let byMonth = events.reduce(into: [EventMonth: [TimelineEvent]]()) { result, event in
			if event.span == nil, let month = event.month { result[month, default: []].append(event) }
		}
		let spans = events.reduce(into: [PredictedDate: [TimelineEvent]]()) { result, event in
			if let span = event.span { result[span, default: []].append(event) }
		}
		let months = Array(byMonth.keys) + spans.keys.map(\.last)
		let newest = max(months.max() ?? today, today)
		let oldest = min(months.min() ?? today, today)

		var rows: [TimelineRow] = []
		for index in stride(from: newest.index, through: oldest.index, by: -1) {
			let month = EventMonth(index: index)
			let key = "\(month.year)-\(month.month)"
			if month == newest || month.month == 12 {
				rows.append(TimelineRow(id: "year-\(month.year)", month: month, kind: .year))
			}
			// Longer spans first, since they reach further back.
			let ending = spans.keys
				.filter { $0.last == month }
				.sorted { $0.first < $1.first }
			for span in ending {
				rows.append(TimelineRow(id: "span-\(span.title)", month: month, kind: .events(spans[span] ?? []), span: span))
			}
			var inMonth = byMonth[month] ?? []
			if month == today {
				let futureInMonth = inMonth.filter { event in
					switch event {
						case .upcoming: true
						case let .confirmed(confirmed): !confirmed.hasEnded(at: now)
						case .past: false
					}
				}
				let futureIDs = Set(futureInMonth.map(\.id))
				inMonth.removeAll { futureIDs.contains($0.id) }
				if !futureInMonth.isEmpty {
					rows.append(TimelineRow(id: "next-\(key)", month: month, kind: .events(futureInMonth)))
				}
				if !liveConfirmed.isEmpty {
					rows.append(TimelineRow(id: "live-\(key)", month: month, kind: .events(liveConfirmed.map(TimelineEvent.confirmed))))
				}
				if upcoming.isEmpty, confirmed.isEmpty {
					rows.append(TimelineRow(id: "noPredictions", month: month, kind: .noPredictions))
				}
				rows.append(TimelineRow(id: todayID, month: month, kind: .today))
			}
			rows.append(TimelineRow(id: "month-\(key)", month: month, kind: inMonth.isEmpty ? .quiet : .events(inMonth)))
		}
		return rows
	}
}
