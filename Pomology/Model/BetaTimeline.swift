import Foundation

/// Every beta, release candidate and release of one update of one platform, such as iOS 27.4, from `Data/Betas`.
/// Each platform has its own timeline, even when Apple ships the same build to several.
nonisolated struct BetaTimeline: Decodable, Hashable, Identifiable, Sendable {
	/// In the order they're listed. HomePod and HomeView have betas, but no systems in the catalogue.
	enum Platform: String, Decodable, CaseIterable, Identifiable, Sendable {
		case iOS, iPadOS, macOS, watchOS, tvOS, visionOS
		case homePod = "HomePod Software"
		case homeView = "HomeView Software"

		var id: Self { self }

		/// The platform in ids, such as `ios` or `homepod`.
		var slug: String {
			switch self {
				case .homePod: "homepod"
				case .homeView: "homeview"
				case .iOS, .iPadOS, .macOS, .watchOS, .tvOS, .visionOS: rawValue.lowercased()
			}
		}

		/// Stands in for a system's icon where the catalogue has no system for the platform.
		var symbol: String {
			switch self {
				case .iOS: "iphone"
				case .iPadOS: "ipad"
				case .macOS: "macbook"
				case .watchOS: "applewatch"
				case .tvOS: "appletv"
				case .visionOS: "visionpro"
				case .homePod: "homepod"
				case .homeView: "display"
			}
		}
	}

	/// One thing that changed since the build before.
	struct Change: Decodable, Hashable, Sendable {
		let text: String
		let symbol: String
		/// The source in the timeline's `sources` that reports it.
		let source: String
		/// The catalogue devices it's limited to. `nil` means every device that runs the update.
		let devices: [String]?
	}

	struct Build: Decodable, Hashable, Identifiable, Sendable {
		enum Stage: String, Decodable, Sendable {
			case developerBeta, publicBeta, releaseCandidate, release
		}

		let stage: Stage
		/// Which beta or release candidate it is. Apple's first release candidate has none.
		let number: Int?
		/// A second build of the same beta, which Apple calls v2.
		let revision: Int?
		/// Apple's build number, such as 24D5036h. Predictions have none.
		let build: String?
		/// `yyyy-MM-dd` in Australia. A prediction can give a month, quarter, half or year instead.
		let date: String
		let predicted: Bool?
		let note: String?
		/// For a prediction, what the build is expected to bring.
		let expected: String?
		let evidence: [Evidence]?
		let changes: [Change]?

		var id: String {
			"\(stage.rawValue).\(number ?? 0).\(revision ?? 1).\(build ?? "")"
		}

		var isPredicted: Bool {
			predicted == true
		}

		/// Such as "Beta 2", "Public Beta 1", "RC" or "Release".
		var title: String {
			let name: String = switch stage {
				case .developerBeta:
					"Beta \(number ?? 1)"
				case .publicBeta:
					"Public Beta \(number ?? 1)"
				case .releaseCandidate:
					number.map { "RC \($0)" } ?? String(localized: "RC")
				case .release:
					String(localized: "Release")
			}
			guard let revision else { return name }
			return "\(name) (v\(revision))"
		}

		/// The date as people read it, such as "16 Dec 2026", "Q1 2027" or "H1 2027".
		var dateText: String {
			BetaDate.text(date)
		}
	}

	let id: String
	let platform: Platform
	let major: Int
	let minor: Int
	/// A prediction, written by hand: what the update is expected to bring.
	let expected: String?
	/// Oldest first, with predictions after every real build.
	let builds: [Build]
	let sources: [String: Source]?

	/// Such as 27.4, or 28 for a major version's first release.
	var version: String {
		minor == 0 ? String(major) : "\(major).\(minor)"
	}

	var title: String {
		"\(platform.rawValue) \(version)"
	}

	/// The id of the system it belongs to, such as `ios-27`, whether or not the catalogue has it.
	var systemID: String {
		"\(platform.slug)-\(major)"
	}

	/// The newest build that has come out, or the first prediction when none has.
	var latest: Build? {
		builds.last { !$0.isPredicted } ?? builds.first
	}

	/// Nothing in it has come out yet.
	var isPredicted: Bool {
		builds.allSatisfy(\.isPredicted)
	}

	/// The builds to show, newest first.
	var newestFirst: [Build] {
		builds.reversed()
	}

	/// Where a change's source is, for opening it.
	func source(for change: Change) -> Source? {
		sources?[change.source]
	}

	/// Where a build's date and number come from.
	func source(for build: Build) -> Source? {
		build.evidence?.first.flatMap { sources?[$0.source] }
	}
}

/// A beta's date: a day for one that has come out, and a month, quarter, half or year for a prediction.
nonisolated enum BetaDate {
	static func text(_ value: String) -> String {
		let parts = value.split(separator: "-").map(String.init)
		guard let year = parts.first else { return value }
		switch parts.count {
			case 3:
				var calendar = Calendar(identifier: .gregorian)
				calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
				let numbers = parts.compactMap { Int($0) }
				guard numbers.count == 3,
				      let date = calendar.date(from: DateComponents(year: numbers[0], month: numbers[1], day: numbers[2]))
				else { return value }
				var style = Date.FormatStyle(date: .abbreviated, time: .omitted)
				style.timeZone = calendar.timeZone
				return date.formatted(style)
			case 2:
				let part = parts[1]
				switch part {
					case "Q1", "Q2", "Q3", "Q4":
						return "\(part) \(year)"
					case "H1":
						return "H1 \(year)"
					case "H2":
						return "H2 \(year)"
					default:
						guard let month = Int(part), (1 ... 12).contains(month) else { return value }
						let names = Calendar(identifier: .gregorian).monthSymbols
						return "\(names[month - 1]) \(year)"
				}
			default:
				return year
		}
	}
}
