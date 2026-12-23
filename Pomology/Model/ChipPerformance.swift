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
		/// The day the first device with the chip was announced, such as "2024-09-09". Empty when it isn't known.
		let introduced: String
		/// The chip's place in its family by name, for chips introduced on the same day.
		let order: [Int]

		var id: String { chipID }

		/// Newest first. Of chips introduced together, the higher one leads, so M4 Max is above M4 Pro.
		static func isNewer(_ left: Rung, _ right: Rung) -> Bool {
			if left.introduced != right.introduced { return left.introduced > right.introduced }
			if left.order != right.order { return right.order.lexicographicallyPrecedes(left.order) }
			return left.name.localizedStandardCompare(right.name) == .orderedAscending
		}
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
	/// Every family with scores, in the order lists show them.
	let families: [Family]
	private let familiesByChip: [String: Family]

	init(devices: [Device], parts: [String: Part]) {
		var grouped: [String: [Entry]] = [:]
		var maxSingle = 0.0
		var maxMulti = 0.0
		var introduced: [String: String] = [:]
		for device in devices {
			// Devices without scores count too, since one of them can be the first with its chip.
			if let chipID = device.specs["chip"]?.value.string, let day = device.specs["announced"]?.value.string ?? device.released {
				introduced[chipID] = min(introduced[chipID] ?? day, day)
			}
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
		let families = Self.families(scores: scores, parts: parts, introduced: introduced)
		self.families = families
		familiesByChip = Dictionary(
			families.flatMap { family in family.lines.flatMap(\.rungs).map { ($0.chipID, family) } },
			uniquingKeysWith: { first, _ in first }
		)
	}

	/// Every device with scores that uses this chip, fastest first.
	func entries(for chipID: String) -> [Entry] { entriesByChip[chipID] ?? [] }
	func scores(for chipID: String) -> Scores? { scoresByChip[chipID] }
	/// The family a chip is listed in, if it has scores.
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
			return Placement(family: "Intel", line: "Intel Core", order: [generation, 0, 0])
		}
		// Processors from before Core was numbered by generation, such as "Intel Core 2 Duo".
		if name.hasPrefix("Intel Core") {
			return Placement(family: "Intel", line: "Intel Core", order: [0, 0, 0])
		}
		// Xeon names don't follow an order, so only their dates decide.
		if name.hasPrefix("Intel Xeon") {
			return Placement(family: "Intel", line: "Intel Xeon", order: [0, 0, 0])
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

	private static func families(scores: [String: Scores], parts: [String: Part], introduced: [String: String]) -> [Family] {
		var placed: [String: [(rung: Rung, line: String)]] = [:]
		for (id, chipScores) in scores {
			guard let part = parts[id], let placement = place(part.name) else { continue }
			let rung = Rung(chipID: id, name: part.name, scores: chipScores, introduced: introduced[id] ?? "", order: placement.order)
			placed[placement.family, default: []].append((rung, placement.line))
		}
		let familyOrder = ["A-series", "M-series", "Intel"]
		return familyOrder.compactMap { title in
			guard let members = placed[title] else { return nil }
			let lineTitles = Set(members.map(\.line)).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
			let lines = lineTitles.map { lineTitle in
				let rungs = members
					.filter { $0.line == lineTitle }
					.map(\.rung)
					.sorted(by: Rung.isNewer)
				return Line(title: lineTitle, rungs: rungs)
			}
			return Family(title: title, lines: lines)
		}
	}
}
