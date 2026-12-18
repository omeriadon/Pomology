import Foundation

/// Geekbench 6 scores gathered by chip, worked out once for the whole catalogue.
///
/// Scores belong to devices, since the same chip can score differently in a fanless MacBook Air and a
/// MacBook Pro. A chip's performance is therefore the set of its devices' scores.
nonisolated struct ChipPerformance: Sendable {
	/// One device's scores. A score the catalogue doesn't have is `nil`, and never counted.
	nonisolated struct Entry: Identifiable, Hashable, Sendable {
		let deviceID: String
		let deviceName: String
		let chipID: String
		/// The chip version this device has, such as "9-core CPU, 10-core GPU".
		let variantName: String?
		let single: Double?
		let multi: Double?

		var id: String { deviceID }
	}

	/// The middle score for each measure. Either can be unknown.
	nonisolated struct Scores: Hashable, Sendable {
		let single: Double?
		let multi: Double?
		/// How many devices the scores come from.
		let count: Int
		/// The lowest and highest, for showing how far devices differ.
		let multiRange: ClosedRange<Double>?
	}

	/// A chip in a ladder.
	nonisolated struct Rung: Identifiable, Hashable, Sendable {
		let chipID: String
		let name: String
		let scores: Scores
		/// The chip it replaced, when both it and this chip have scores.
		let predecessorName: String?
		let singleChange: Double?
		let multiChange: Double?

		var id: String { chipID }
	}

	/// A line of chips within a series, such as the M Pro chips in the M series.
	nonisolated struct Line: Identifiable, Hashable, Sendable {
		let title: String
		let rungs: [Rung]

		var id: String { title }
	}

	/// Chips that share a name pattern, such as every A-series chip.
	nonisolated struct Family: Identifiable, Hashable, Sendable {
		let title: String
		let lines: [Line]

		var id: String { title }
	}

	/// The highest score in the catalogue for each measure. Every bar is scaled to these, so chips and
	/// devices are directly comparable.
	let maxSingle: Double
	let maxMulti: Double
	private let entriesByChip: [String: [Entry]]
	private let scoresByChip: [String: Scores]
	private let familiesByChip: [String: Family]

	init(devices: [Device], parts: [String: Part]) {
		var grouped: [String: [Entry]] = [:]
		var maxSingle = 0.0
		var maxMulti = 0.0
		for device in devices {
			let single = device.specs["geekbenchSingleCore"]?.value.number
			let multi = device.specs["geekbenchMultiCore"]?.value.number
			guard single != nil || multi != nil, let chip = device.specs["chip"], let chipID = chip.value.string else { continue }
			let variantName = chip.variant.flatMap { id in parts[chipID]?.variants?.first { $0.id == id }?.name }
			grouped[chipID, default: []].append(Entry(deviceID: device.id, deviceName: device.name, chipID: chipID, variantName: variantName, single: single, multi: multi))
			maxSingle = max(maxSingle, single ?? 0)
			maxMulti = max(maxMulti, multi ?? 0)
		}
		self.maxSingle = maxSingle
		self.maxMulti = maxMulti
		// Highest multi-core first, so the fastest device for the chip leads.
		entriesByChip = grouped.mapValues { $0.sorted { ($0.multi ?? 0, $0.single ?? 0) > ($1.multi ?? 0, $1.single ?? 0) } }
		let scores = grouped.mapValues { Self.summary(of: $0) }
		scoresByChip = scores
		familiesByChip = Self.families(scores: scores, parts: parts)
	}

	/// Every device with scores that uses this chip, fastest first.
	func entries(for chipID: String) -> [Entry] { entriesByChip[chipID] ?? [] }
	func scores(for chipID: String) -> Scores? { scoresByChip[chipID] }
	/// The family a chip is listed in, if at least two chips in it have scores.
	func family(for chipID: String) -> Family? { familiesByChip[chipID] }

	private static func summary(of entries: [Entry]) -> Scores {
		let multis = entries.compactMap(\.multi)
		return Scores(
			single: median(entries.compactMap(\.single)),
			multi: median(multis),
			count: entries.count,
			multiRange: multis.min().flatMap { low in multis.max().map { low ... $0 } }
		)
	}

	private static func median(_ values: [Double]) -> Double? {
		guard !values.isEmpty else { return nil }
		let sorted = values.sorted()
		let middle = sorted.count / 2
		return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
	}

	// MARK: Families

	/// Where a chip sits: its family, its line within it, and its place in the order.
	private nonisolated struct Placement {
		let family: String
		let line: String
		let order: [Int]
	}

	/// Works a chip's place out from its name: "A18 Pro" is the A series, "M4 Max" the M Max line.
	private static func place(_ name: String) -> Placement? {
		if name.hasPrefix("Intel Core (") {
			let generation = Int(name.dropFirst("Intel Core (".count).prefix { $0.isNumber }) ?? 0
			return Placement(family: "Intel Core", line: "Intel Core", order: [generation, 0, 0])
		}
		let words = name.split(separator: " ")
		guard let first = words.first, let letter = first.first, letter == "A" || letter == "M" else { return nil }
		let rest = first.dropFirst()
		let digits = rest.prefix { $0.isNumber }
		guard let generation = Int(digits) else { return nil }
		let variant = switch rest.dropFirst(digits.count) {
			case "": 0
			case "X": 1
			case "Z": 2
			default: -1
		}
		let suffix = words.dropFirst().first.map(String.init)
		let tier = ["Pro", "Max", "Ultra"].firstIndex(of: suffix ?? "").map { $0 + 1 } ?? 0
		// Names like "A12 Bionic" carry a word that isn't a tier. A letter after the number other than X or Z is left out.
		guard variant >= 0 else { return nil }
		return Placement(
			family: "\(letter)-series",
			line: letter == "M" && tier > 0 ? "M \(suffix ?? "")" : "\(letter)",
			order: [generation, variant, tier]
		)
	}

	private static func families(scores: [String: Scores], parts: [String: Part]) -> [String: Family] {
		var placed: [String: [(part: Part, placement: Placement)]] = [:]
		for (id, _) in scores {
			guard let part = parts[id], let placement = place(part.name) else { continue }
			placed[placement.family, default: []].append((part, placement))
		}
		var result: [String: Family] = [:]
		for (title, members) in placed where members.count >= 2 {
			let lineTitles = Array(Set(members.map(\.placement.line))).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
			let lines = lineTitles.map { lineTitle in
				let rungs = members
					.filter { $0.placement.line == lineTitle }
					.sorted { $0.placement.order.lexicographicallyPrecedes($1.placement.order) }
					.compactMap { member in rung(for: member.part, scores: scores, parts: parts) }
				return Line(title: lineTitle, rungs: rungs)
			}
			let family = Family(title: title, lines: lines)
			for member in members { result[member.part.id] = family }
		}
		return result
	}

	private static func rung(for part: Part, scores: [String: Scores], parts: [String: Part]) -> Rung? {
		guard let own = scores[part.id] else { return nil }
		let previous = part.predecessor.flatMap { id in scores[id].map { (parts[id], $0) } }
		return Rung(
			chipID: part.id,
			name: part.name,
			scores: own,
			predecessorName: previous?.0?.name,
			singleChange: change(from: previous?.1.single, to: own.single),
			multiChange: change(from: previous?.1.multi, to: own.multi)
		)
	}

	private static func change(from old: Double?, to new: Double?) -> Double? {
		guard let old, let new, old > 0 else { return nil }
		return (new - old) / old
	}
}
