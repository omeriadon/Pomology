import Defaults
import SwiftUI

/// The colours a table cell can have, from the best value to the worst.
nonisolated enum TableColour: CaseIterable {
	case cyan, blue, green, yellow, orange, red, purple

	var colour: Color {
		switch self {
			case .cyan: .cyan
			case .blue: .blue
			case .green: .green
			case .yellow: .yellow
			case .orange: .orange
			case .red: .red
			case .purple: .purple
		}
	}

	/// Best first. The colours most alike, cyan with blue and yellow with orange, are only used together once the others run out.
	static func ranked(_ count: Int) -> [TableColour] {
		switch count {
			case ...1: [.green]
			case 2: [.green, .red]
			case 3: [.green, .yellow, .red]
			case 4: [.blue, .green, .yellow, .red]
			case 5: [.blue, .green, .yellow, .red, .purple]
			case 6: [.cyan, .blue, .green, .yellow, .red, .purple]
			default: allCases
		}
	}

	/// For values that are only different, not better or worse. No two alike are side by side.
	static func neutral(_ count: Int) -> [TableColour] {
		Array([.blue, .purple, .cyan, .orange, .green, .yellow, .red].prefix(count))
	}
}

/// What someone has chosen for one table column. Anything `nil` is automatic.
nonisolated struct TableColumnStyle: Codable, Hashable, Defaults.Serializable {
	enum Best: String, Codable {
		case highest, lowest, neither
	}

	static let countRange = 2 ... TableColour.allCases.count

	/// How many colours, or 0 for none.
	var count: Int?
	var best: Best?

	static func key(for property: Property, in category: DeviceCategory) -> String {
		"\(category.rawValue).\(property.key)"
	}

	static func defaultBest(for property: Property) -> Best {
		switch property.better {
			case .higher: .highest
			case .lower: .lowest
			case nil: .neither
		}
	}
}

/// The colour of every cell in one column. Values are compared with the devices listed, so filtering spreads the colours out again.
nonisolated struct TableShading {
	struct Band {
		let colour: TableColour
		let devices: [Device.ID]
		/// The lowest and highest rows with this colour. The same row twice when there's one value.
		let low: SpecRow
		let high: SpecRow
	}

	/// Whether the values have an order, so one end of them can be the best.
	private(set) var isOrdered = false
	/// Best first.
	private(set) var bands: [Band] = []
	private(set) var colours: [Device.ID: TableColour] = [:]

	init(property: Property, devices: [Device], style: TableColumnStyle?, catalogue: Catalogue) {
		let id = Catalogue.columnRowID(for: property)
		let known = devices.compactMap { device in
			catalogue.row(id, for: device).flatMap { $0.isKnown ? (device: device.id, row: $0) : nil }
		}
		isOrdered = Self.isOrdered(property)
		guard style?.count != 0 else { return }
		let count = style?.count.map { min($0, TableColour.allCases.count) }
		bands = isOrdered
			? Self.orderedBands(known, best: style?.best ?? TableColumnStyle.defaultBest(for: property), count: count)
			: Self.unorderedBands(known, count: count)
		for band in bands {
			for device in band.devices { colours[device] = band.colour }
		}
	}

	private static func isOrdered(_ property: Property) -> Bool {
		switch property.type {
			case .number, .numbers, .boolean, .money, .resolution, .wirelessCharging: true
			// Options are only listed from worst to best when there's a better one.
			case .choice, .choices: property.better != nil
			case .text, .texts, .date, .link, .links: false
		}
	}

	private static func orderedBands(_ known: [(device: Device.ID, row: SpecRow)], best: TableColumnStyle.Best, count: Int?) -> [Band] {
		let ranked = known.compactMap { entry in entry.row.rank.map { (rank: $0, entry: entry) } }
		let groups = Dictionary(grouping: ranked, by: \.rank).sorted { $0.key < $1.key }
		// With one value there's nothing to tell apart.
		guard groups.count > 1 else { return [] }
		let ends = Breaks(values: groups.map(\.key), weights: groups.map { Double($0.value.count) }).ends(count: count)
		let colours = best == .neither ? TableColour.neutral(ends.count) : TableColour.ranked(ends.count)
		var start = 0
		var bands: [Band] = []
		for (index, end) in ends.enumerated() {
			let slice = groups[start ..< end]
			start = end
			guard let low = slice.first?.value.first?.entry.row, let high = slice.last?.value.first?.entry.row else { continue }
			bands.append(Band(
				colour: colours[best == .lowest ? index : ends.count - 1 - index],
				devices: slice.flatMap { $0.value.map(\.entry.device) },
				low: low,
				high: high
			))
		}
		return best == .lowest ? bands : bands.reversed()
	}

	/// A colour for each value, most common first. With too many values to tell apart, none unless someone asks for them.
	private static func unorderedBands(_ known: [(device: Device.ID, row: SpecRow)], count: Int?) -> [Band] {
		let groups = Dictionary(grouping: known) { entry in
			let names = entry.row.value.strings
			// The chip row lists every chip, and the main one is first.
			return entry.row.property.type == .link ? Array(names.prefix(1)) : names
		}
		.sorted { ($1.value.count, $0.key.joined()) < ($0.value.count, $1.key.joined()) }
		guard groups.count > 1, count != nil || groups.count <= TableColour.allCases.count else { return [] }
		let shown = groups.prefix(count ?? groups.count)
		return zip(shown, TableColour.neutral(shown.count)).compactMap { group, colour in
			guard let row = group.value.first?.row else { return nil }
			return Band(colour: colour, devices: group.value.map(\.device), low: row, high: row)
		}
	}
}

/// Splits sorted values where the gaps between them fall naturally (Jenks natural breaks), so close values share a colour.
private nonisolated struct Breaks {
	/// How much of the variation the colours have to explain before another one stops being worth it.
	private static let goodEnough = 0.92
	private static let mostAutomatic = 5

	private let size: Int
	private var weight: [Double] = [0]
	private var sum: [Double] = [0]
	private var squares: [Double] = [0]

	init(values: [Double], weights: [Double]) {
		size = values.count
		// Doubling matters more than adding when values span a wide range, as with storage.
		let isWide = values[0] > 0 && values[size - 1] / values[0] >= 8
		for (value, count) in zip(values, weights) {
			let value = isWide ? log(value) : value
			weight.append(weight[weight.count - 1] + count)
			sum.append(sum[sum.count - 1] + value * count)
			squares.append(squares[squares.count - 1] + value * value * count)
		}
	}

	/// How spread out the values from `start` up to `end` are.
	private func spread(_ start: Int, _ end: Int) -> Double {
		let total = sum[end] - sum[start]
		return max(0, squares[end] - squares[start] - total * total / (weight[end] - weight[start]))
	}

	/// Where each group ends. Without a count, it's the fewest groups that fit the values well.
	func ends(count: Int?) -> [Int] {
		let most = min(size, count ?? Self.mostAutomatic)
		let everything = spread(0, size)
		var costs = (0 ... size).map { $0 == 0 ? 0 : spread(0, $0) }
		// For each number of groups after the first, where the last group starts.
		var starts: [[Int]] = []
		for groups in stride(from: 2, through: most, by: 1) {
			var next = [Double](repeating: .infinity, count: size + 1)
			var start = [Int](repeating: 0, count: size + 1)
			for end in groups ... size {
				for split in (groups - 1) ..< end {
					let cost = costs[split] + spread(split, end)
					if cost < next[end] {
						next[end] = cost
						start[end] = split
					}
				}
			}
			costs = next
			starts.append(start)
			if count == nil, costs[size] <= everything * (1 - Self.goodEnough) { break }
		}
		var ends = [size]
		for start in starts.reversed() { ends.append(start[ends[ends.count - 1]]) }
		return ends.reversed()
	}
}
