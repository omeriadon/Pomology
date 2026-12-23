import Foundation

nonisolated enum CatalogueDates {
	/// A catalogue date as a `Date`, read in UTC like the app does.
	static func date(_ text: String?) -> Date? {
		text.flatMap { try? Date($0, strategy: .iso8601.year().month().day()) }
	}

	/// Such as "13 Sep 2017", "March 2027" or "Q1 2027".
	static func title(_ text: String) -> String {
		BetaDate.text(text)
	}
}

/// Where in time a predicted event is, for finding the next one.
nonisolated enum UpcomingTiming {
	/// Months since year 0, at the last month it could be.
	static func index(_ date: String) -> Int? {
		let parts = date.split(separator: "-").map(String.init)
		guard let year = parts.first.flatMap({ Int($0) }) else { return nil }
		guard parts.count > 1 else { return year * 12 + 12 }
		let part = parts[1]
		if part.hasPrefix("Q"), let number = Int(part.dropFirst()) { return year * 12 + number * 3 }
		if part.hasPrefix("H"), let number = Int(part.dropFirst()) { return year * 12 + number * 6 }
		return Int(part).map { year * 12 + $0 }
	}

	static var currentIndex: Int {
		let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: .now)
		return (parts.year ?? 0) * 12 + (parts.month ?? 1)
	}

	/// Predictions that haven't passed, soonest first.
	static func coming(in catalogue: Catalogue) -> [UpcomingEvent] {
		catalogue.upcomingEvents
			.compactMap { event in index(event.date).map { (event, $0) } }
			.filter { $0.1 >= currentIndex }
			.sorted { ($0.1, $0.0.id) < ($1.1, $1.0.id) }
			.map(\.0)
	}
}
