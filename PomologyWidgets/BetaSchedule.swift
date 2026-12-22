import Foundation

/// Where one update of one platform is up to, and the build after that.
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
	/// One status for each platform, in the catalogue's order.
	/// A `version`, such as "27.4", shows that update on every platform that has it.
	/// Without one, or when no platform has a build of it, each platform shows its latest update.
	static func statuses(from timelines: [BetaTimeline], version: String? = nil, calendar: Calendar = .current) -> [BetaStatus] {
		if let version {
			let chosen = BetaTimeline.Platform.allCases.compactMap { platform in
				timelines.first { $0.platform == platform && $0.versionID == version }.flatMap { status(for: $0, calendar: calendar) }
			}
			if !chosen.isEmpty { return chosen }
		}
		return BetaTimeline.Platform.allCases.compactMap { platform in
			latest(of: timelines.filter { $0.platform == platform }).flatMap { status(for: $0, calendar: calendar) }
		}
	}

	/// The versions with a build that has come out on any platform, newest first, each with the platforms that have it.
	static func versions(in timelines: [BetaTimeline]) -> [(id: String, name: String, platforms: [BetaTimeline.Platform])] {
		let real = timelines.filter { !$0.isPredicted }
		return Dictionary(grouping: real, by: \.versionID)
			.values
			.sorted { ($0[0].major, $0[0].minor) > ($1[0].major, $1[0].minor) }
			.map { group in
				(group[0].versionID, group[0].version, BetaTimeline.Platform.allCases.filter { platform in group.contains { $0.platform == platform } })
			}
	}

	/// The systems to show when there isn't room for them all: betas in progress first, then the most recent.
	static func prominent(_ statuses: [BetaStatus], limit: Int) -> [BetaStatus] {
		Array(statuses.sorted { ($0.isRelease ? 0 : 1, $0.latestDate) > ($1.isRelease ? 0 : 1, $1.latestDate) }.prefix(limit))
	}

	/// One platform's newest update with a beta in progress, or its newest update when there's none.
	/// An update is in progress when its newest real build is a beta or release candidate, unless a newer update has been released.
	/// So a maintenance beta of an older version never beats a newer one.
	private static func latest(of timelines: [BetaTimeline]) -> BetaTimeline? {
		let real = timelines.filter { !$0.isPredicted }.sorted { ($0.major, $0.minor) < ($1.major, $1.minor) }
		let released = real.last { timeline in timeline.builds.contains { !$0.isPredicted && $0.stage == .release } }
		let inProgress = real.last { timeline in
			guard timeline.latest?.stage != .release else { return false }
			guard let released else { return true }
			return (timeline.major, timeline.minor) >= (released.major, released.minor)
		}
		return inProgress ?? real.last
	}

	private static func status(for timeline: BetaTimeline, calendar: Calendar) -> BetaStatus? {
		guard let build = timeline.builds.last(where: { !$0.isPredicted }), let date = EventDate(build.date, calendar: calendar)?.start else { return nil }
		let isRelease = build.stage == .release

		let realDates = timelineDates(timeline, calendar: calendar)
		let betweenBuilds = zip(realDates, realDates.dropFirst()).map { calendar.dateComponents([.day], from: $0, to: $1).day ?? 0 }.filter { $0 > 0 }
		let median = median(of: betweenBuilds) ?? 14

		var next: BetaStatus.Next = .none
		if !isRelease {
			if let predicted = timeline.builds.first(where: \.isPredicted) {
				let parsed = EventDate(predicted.date, calendar: calendar)
				next = .predicted(parsed?.isExact == true ? parsed?.start : nil, text: parsed?.expectedText(now: .now, calendar: calendar) ?? predicted.dateText)
			} else if let estimate = calendar.date(byAdding: .day, value: median, to: date) {
				next = .estimated(estimate)
			}
		}
		var gap = median
		if case let .predicted(date?, _) = next { gap = max(1, calendar.dateComponents([.day], from: date, to: date).day ?? median) }

		return BetaStatus(
			platform: timeline.platform,
			title: timeline.title,
			stage: stageText(build),
			latestDate: date,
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

nonisolated extension BetaTimeline {
	/// Such as "27.4" or "28.0", the same for every platform. The widget's saved setting holds it, so it mustn't change.
	var versionID: String {
		"\(major).\(minor)"
	}
}
