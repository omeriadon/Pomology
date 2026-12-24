import Defaults
import Foundation
import SwiftUI

nonisolated enum UnitSystem: String, CaseIterable, Identifiable, Defaults.Serializable {
	case metric, imperial

	var id: Self { self }
	var title: String { self == .metric ? String(localized: "Metric") : String(localized: "Imperial") }

	func convert(_ value: Double, from unit: String) -> (value: Double, unit: String) {
		guard self == .imperial else { return (value, unit) }
		return switch unit {
			case "mm": (value / 25.4, "in")
			case "g": (value / 28.349523125, "oz")
			case "m": (value * 3.280839895, "ft")
			default: (value, unit)
		}
	}

	/// A measurement in these units, as the dimension drawings label it.
	func text(_ value: Double, unit: String) -> String {
		let (converted, displayUnit) = convert(value, from: unit)
		return "\(converted.formatted(.number.precision(.fractionLength(0 ... 2))))\u{00A0}\(displayUnit)"
	}
}

/// Turns raw values into text in SF Mono.
struct SpecFormatter {
	var units: UnitSystem
	var catalogue: Catalogue

	struct Piece {
		let text: String
	}

	func plain(_ row: SpecRow?) -> String {
		pieces(row).map(\.text).joined()
	}

	func text(_ row: SpecRow?) -> Text {
		Self.text(of: pieces(row))
	}

	/// Short enough for a table: the smallest and largest of several sizes, or the first of several names.
	func compact(_ row: SpecRow?) -> String {
		guard let row, row.displayText == nil, var spec = row.spec else { return plain(row) }
		func only(_ value: JSONValue) -> String {
			spec.value = .array([value])
			return plain(SpecRow(id: row.id, label: row.label, group: row.group, property: row.property, spec: spec, source: nil))
		}
		switch row.property.type {
			case .numbers:
				let numbers = row.value.numbers
				guard numbers.count > 2, let low = numbers.min(), let high = numbers.max() else { return plain(row) }
				return "\(only(.number(low)))–\(only(.number(high)))"
			case .link, .links, .texts, .choices:
				let names = row.value.strings
				guard names.count > 1 else { return plain(row) }
				let first = only(.string(names[0]))
				// Only the chip row has several of what's one link, and the main chip comes first.
				return row.property.type == .link ? first : "\(first) +\(names.count - 1)"
			default:
				// Device pages turn some refresh rates into yes or no. A table has room for the number.
				guard row.property.key == "refreshRate", let rate = row.value.number else { return plain(row) }
				return measurement(rate, unit: row.property.unit).map(\.text).joined()
		}
	}

	private static func text(of pieces: [Piece]) -> Text {
		Text(verbatim: pieces.map(\.text).joined()).fontDesign(.monospaced)
	}

	private func pieces(_ row: SpecRow?) -> [Piece] {
		guard let row, row.isKnown else { return [Piece(text: "—")] }
		if let displayText = row.displayText {
			return [Piece(text: displayText)]
		}
		let property = row.property
		if row.label == "ProMotion" || property.key == "displayRefreshRate" {
			guard let rate = row.value.number else { return [Piece(text: "—")] }
			return [Piece(text: rate >= 120 ? "Yes" : "—")]
		}
		if property.key == "dustResistant" {
			return [Piece(text: row.value.bool == true ? "IP6X" : "—")]
		}
		switch property.type {
			case .number:
				guard let number = row.value.number else { break }
				if row.spec?.byStorage != nil {
					return Array(row.numbers.map { measurement($0, unit: property.unit) }.joined(separator: [Piece(text: " or ")]))
				}
				return measurement(number, unit: property.unit)
			case .numbers:
				if row.value.numbers.isEmpty { return [Piece(text: "None")] }
				if ["storage", "storageOptions", "storageToOrder"].contains(property.key) { return joined(row.value.numbers.map(storage)) }
				// A corner profile is a list of x and y pairs for drawing, so show how many points it has rather than every figure.
				if ["bodyCornerProfile", "screenCornerProfile"].contains(property.key) { return [Piece(text: "\(row.value.numbers.count / 2) points")] }
				return joined(row.value.numbers.map { measurement($0, unit: property.unit) })
			case .boolean:
				return [Piece(text: row.value.bool == true ? "Yes" : "No")]
			case .text, .choice:
				return [Piece(text: row.value.string.map(CatalogueTranslation.text) ?? "—")]
			case .texts, .choices:
				let values = row.value.strings
				return [Piece(text: values.isEmpty ? "None" : values.map(CatalogueTranslation.text).joined(separator: ", "))]
			case .date:
				guard let date = Self.date(row.value.string) else { break }
				return [Piece(text: date.formatted(Self.dateStyle))]
			case .money:
				guard let amount = row.value.price else { break }
				return [Piece(text: Region.current.currencyPrefix + amount.formatted(.number.precision(.fractionLength(0 ... 2))))]
			case .resolution:
				let sides = row.value.numbers.map { Piece(text: $0.formatted(.number.grouping(.never))) }
				return Array(sides.map { [$0] }.joined(separator: [Piece(text: " × ")]))
			case .wirelessCharging:
				guard let charging = WirelessCharging(row.value) else { break }
				guard let speed = charging.speed else { return [Piece(text: charging.standard.title)] }
				return [Piece(text: charging.standard.title + ", ")] + measurement(speed, unit: "W")
			case .link, .links:
				let names = row.value.strings.map { $0 == "none" ? "None" : catalogue.parts[$0]?.name ?? $0 }
				return [Piece(text: names.joined(separator: ", "))]
		}
		return [Piece(text: "—")]
	}

	private func measurement(_ number: Double, unit: String?) -> [Piece] {
		let (value, unit) = unit.map { units.convert(number, from: $0) } ?? (number, "")
		let digits = value == number ? 0 ... 2 : 0 ... 1
		let text = value.formatted(.number.precision(.fractionLength(digits)))
		// "×" and "MP" sit tight against the number. Everything else gets a space that won't break.
		let gap = unit.isEmpty || unit == "×" || unit == "MP" ? "" : "\u{00A0}"
		return [Piece(text: text), Piece(text: gap + unit)]
	}

	/// A storage size, such as `512GB` or `2TB`.
	func storageSize(_ gigabytes: Double) -> String {
		storage(gigabytes).map(\.text).joined()
	}

	private func storage(_ gigabytes: Double) -> [Piece] {
		let isTerabytes = gigabytes >= 1024
		let value = isTerabytes ? gigabytes / 1024 : gigabytes
		return [Piece(text: value.formatted()), Piece(text: isTerabytes ? "TB" : "GB")]
	}

	private func joined(_ groups: [[Piece]]) -> [Piece] {
		Array(groups.joined(separator: [Piece(text: ", ")]))
	}

	/// Dates in the catalogue have no time zone, so parse and show them in the same one.
	private static let dateStyle = Date.FormatStyle(date: .abbreviated, time: .omitted, timeZone: .gmt)

	private static func date(_ string: String?) -> Date? {
		string.flatMap { try? Date($0, strategy: .iso8601.year().month().day()) }
	}
}

extension SpecRow {
	/// A number for sorting and "better" highlighting. Nil when there's no meaningful order.
	nonisolated var rank: Double? {
		switch property.type {
			case .number: numbers.max()
			case .numbers: value.numbers.max()
			case .boolean: value.bool.map { $0 ? 1 : 0 }
			case .choice: value.string.flatMap { property.options?.firstIndex(of: $0) }.map(Double.init)
			case .money: value.price
			case .resolution: value.numbers.isEmpty ? nil : value.numbers.reduce(1, *)
			case .wirelessCharging: WirelessCharging(value).map { $0.speed ?? 0 }
			case .choices, .texts, .links: isKnown ? Double(value.strings.count) : nil
			case .text, .date, .link: nil
		}
	}

	/// Orders two rows, always keeping unknown values last.
	static func compare(_ lhs: SpecRow?, _ rhs: SpecRow?, order: SortOrder) -> ComparisonResult {
		let isKnown = (lhs?.isKnown ?? false, rhs?.isKnown ?? false)
		guard let lhs, let rhs, isKnown.0, isKnown.1 else {
			return isKnown.0 == isKnown.1 ? .orderedSame : (isKnown.0 ? .orderedAscending : .orderedDescending)
		}
		let result: ComparisonResult = if let left = lhs.rank, let right = rhs.rank {
			left == right ? .orderedSame : (left < right ? .orderedAscending : .orderedDescending)
		} else {
			(lhs.value.strings.first ?? "").localizedStandardCompare(rhs.value.strings.first ?? "")
		}
		guard order == .reverse else { return result }
		return switch result {
			case .orderedAscending: .orderedDescending
			case .orderedDescending: .orderedAscending
			case .orderedSame: .orderedSame
		}
	}
}
