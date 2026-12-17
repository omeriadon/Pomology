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

/// A date from the catalogue, such as "13 Sep 2017". The catalogue's dates have no time zone.
nonisolated func eventDayTitle(_ day: String) -> String {
	guard let date = try? Date(day, strategy: .iso8601.year().month().day()) else { return day }
	return date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, timeZone: .gmt))
}

/// A past or predicted event, as the timeline lists it.
nonisolated enum TimelineEvent: Identifiable, Hashable, Sendable {
	case past(PastEvent)
	case upcoming(UpcomingEvent)

	var id: String {
		switch self {
			case let .past(event): event.id
			case let .upcoming(event): event.id
		}
	}

	var month: EventMonth? {
		switch self {
			case let .past(event): EventMonth(event.day)
			case let .upcoming(event): EventMonth(event.month)
		}
	}

	var isPredicted: Bool {
		if case .upcoming = self { true } else { false }
	}

	var format: EventFormat? {
		switch self {
			case let .past(event): event.format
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

	/// Every month from the newest to the oldest. Today splits the current month: predictions above, the past below.
	static func rows(past: [PastEvent], upcoming: [UpcomingEvent], today: EventMonth) -> [TimelineRow] {
		let events = past.map(TimelineEvent.past) + upcoming.map(TimelineEvent.upcoming)
		let byMonth = events.reduce(into: [EventMonth: [TimelineEvent]]()) { result, event in
			if let month = event.month { result[month, default: []].append(event) }
		}
		let newest = max(byMonth.keys.max() ?? today, today)
		let oldest = min(byMonth.keys.min() ?? today, today)

		var rows: [TimelineRow] = []
		for index in stride(from: newest.index, through: oldest.index, by: -1) {
			let month = EventMonth(index: index)
			let key = "\(month.year)-\(month.month)"
			if month == newest || month.month == 12 {
				rows.append(TimelineRow(id: "year-\(month.year)", month: month, kind: .year))
			}
			var inMonth = byMonth[month] ?? []
			if month == today {
				let predicted = inMonth.filter(\.isPredicted)
				inMonth.removeAll(where: \.isPredicted)
				if !predicted.isEmpty {
					rows.append(TimelineRow(id: "next-\(key)", month: month, kind: .events(predicted)))
				}
				if upcoming.isEmpty {
					rows.append(TimelineRow(id: "noPredictions", month: month, kind: .noPredictions))
				}
				rows.append(TimelineRow(id: todayID, month: month, kind: .today))
			}
			rows.append(TimelineRow(id: "month-\(key)", month: month, kind: inMonth.isEmpty ? .quiet : .events(inMonth)))
		}
		return rows
	}
}
