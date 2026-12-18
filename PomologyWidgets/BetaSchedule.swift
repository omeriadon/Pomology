import Foundation

/// One platform's newest beta and the one after it.
nonisolated struct BetaStatus: Identifiable, Hashable, Sendable {
	enum Next: Hashable, Sendable {
		/// Written into the catalogue, so it's a prediction someone made.
		case predicted(Date?, text: String)
		/// Worked out from how far apart this update's builds have been.
		case estimated(Date)
		/// Nothing more is coming in this update.
		case none
	}

	let platform: BetaTimeline.Platform
	/// Such as "iOS 27.4".
	let title: String
	/// Such as "beta 4" or "release".
	let stage: String
	let latestDate: Date
	let isRelease: Bool
	let next: Next
	/// The usual days between builds of this update.
	let usualGap: Int

	var id: BetaTimeline.Platform { platform }

	/// How far through the usual wait it is, from 0 to 1.
	func elapsed(at now: Date, calendar: Calendar = .current) -> Double {
		guard !isRelease else { return 1 }
		let days = calendar.dateComponents([.day], from: latestDate, to: calendar.startOfDay(for: now)).day ?? 0
		return min(1, max(0, Double(days) / Double(max(usualGap, 1))))
	}

	/// The date the next build is expected, when there is one.
	var nextDate: Date? {
		switch next {
			case let .predicted(date, _): date
			case let .estimated(date): date
			case .none: nil
		}
	}

	/// Such as "2 days ago".
	func ago(at now: Date) -> String {
		let days = Calendar.current.dateComponents([.day], from: latestDate, to: Calendar.current.startOfDay(for: now)).day ?? 0
		switch days {
			case ..<1: return "today"
			case 1: return "yesterday"
			default: return "\(days) days ago"
		}
	}

	/// Such as "Next expected ~6 Jan".
	func nextText(at now: Date) -> String {
		switch next {
			case let .predicted(date?, _), let .estimated(date):
				let day = date.formatted(.dateTime.day().month(.abbreviated))
				return date < Calendar.current.startOfDay(for: now) ? "Next expected any day" : "Next expected ~\(day)"
			case let .predicted(nil, text):
				return "Next expected \(text)"
			case .none:
				return "No beta in progress"
		}
	}

	/// Such as "iOS 27.4 · beta 4 · 2 days ago".
	func summary(at now: Date) -> String {
		"\(title) · \(stage) · \(ago(at: now))"
	}
}

nonisolated enum BetaSchedule {
	/// The newest build of each platform, newest platform first when `byRecency`, otherwise in the catalogue's order.
	static func statuses(from timelines: [BetaTimeline], byRecency: Bool = false, calendar: Calendar = .current) -> [BetaStatus] {
		let statuses = BetaTimeline.Platform.allCases.compactMap { platform in
			status(for: timelines.filter { $0.platform == platform }, calendar: calendar)
		}
		return byRecency ? statuses.sorted { $0.latestDate > $1.latestDate } : statuses
	}

	private static func status(for timelines: [BetaTimeline], calendar: Calendar) -> BetaStatus? {
		// The update whose newest build is the newest. An older update that's still shipping point releases loses to a newer one.
		let candidates = timelines.compactMap { timeline -> (timeline: BetaTimeline, build: BetaTimeline.Build, date: Date)? in
			guard let build = timeline.builds.last(where: { !$0.isPredicted }), let date = EventDate(build.date, calendar: calendar)?.start else { return nil }
			return (timeline, build, date)
		}
		guard let newest = candidates.max(by: { ($0.date, $0.timeline.major, $0.timeline.minor) < ($1.date, $1.timeline.major, $1.timeline.minor) }) else { return nil }
		let timeline = newest.timeline
		let isRelease = newest.build.stage == .release

		let realDates = timelineDates(timeline, calendar: calendar)
		let betweenBuilds = zip(realDates, realDates.dropFirst()).map { calendar.dateComponents([.day], from: $0, to: $1).day ?? 0 }.filter { $0 > 0 }
		let median = median(of: betweenBuilds) ?? 14

		var next: BetaStatus.Next = .none
		if !isRelease {
			if let predicted = timeline.builds.first(where: \.isPredicted) {
				let parsed = EventDate(predicted.date, calendar: calendar)
				next = .predicted(parsed?.isExact == true ? parsed?.start : nil, text: parsed?.expectedText(now: .now, calendar: calendar) ?? predicted.dateText)
			} else if let estimate = calendar.date(byAdding: .day, value: median, to: newest.date) {
				next = .estimated(estimate)
			}
		}
		var gap = median
		if case let .predicted(date?, _) = next { gap = max(1, calendar.dateComponents([.day], from: newest.date, to: date).day ?? median) }

		return BetaStatus(
			platform: timeline.platform,
			title: timeline.title,
			stage: stageText(newest.build),
			latestDate: newest.date,
			isRelease: isRelease,
			next: next,
			usualGap: gap
		)
	}

	/// The days of an update's real builds, oldest first, with a second build of the same beta counted once.
	private static func timelineDates(_ timeline: BetaTimeline, calendar: Calendar) -> [Date] {
		timeline.builds.filter { !$0.isPredicted }.compactMap { EventDate($0.date, calendar: calendar)?.start }
	}

	private static func median(of values: [Int]) -> Int? {
		guard !values.isEmpty else { return nil }
		let sorted = values.sorted()
		let middle = sorted.count / 2
		return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
	}

	private static func stageText(_ build: BetaTimeline.Build) -> String {
		switch build.stage {
			case .developerBeta: "beta \(build.number ?? 1)"
			case .publicBeta: "public beta \(build.number ?? 1)"
			case .releaseCandidate: build.number.map { "RC \($0)" } ?? "RC"
			case .release: "release"
		}
	}
}
