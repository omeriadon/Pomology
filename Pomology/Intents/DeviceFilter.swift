import AppIntents
import Foundation

/// How a spec is compared with a value.
@available(iOS 27.3, macOS 27.3, *)
nonisolated enum SpecComparison: String, AppEnum, CaseIterable {
	case equals, atLeast, atMost, greaterThan, lessThan, contains

	static let typeDisplayRepresentation: TypeDisplayRepresentation = "Comparison"
	static let caseDisplayRepresentations: [SpecComparison: DisplayRepresentation] = [
		.equals: "Equals",
		.atLeast: "At least",
		.atMost: "At most",
		.greaterThan: "More than",
		.lessThan: "Less than",
		.contains: "Includes",
	]
}

/// What someone asks for when they describe devices, such as "iPads with 120Hz under $1,500". Siri fills it in from the request.
@available(iOS 27.3, macOS 27.3, *)
@AppEntity(.generable)
struct DeviceFilter: TransientAppEntity {
	static let typeDisplayRepresentation: TypeDisplayRepresentation = "Device Filter"

	@EntityProperty(title: "Kind", description: "Only this kind of device: iPhone, iPad, Mac, Apple Watch, Apple Vision Pro, AirPods, iPod, HomePod, Apple TV or HomeView. Leave empty for any kind.")
	var kind: DeviceKind?

	@EntityProperty(title: "Released From", description: "The earliest year it was released, as a four-digit year such as 2021. Leave empty for no limit.")
	var releasedFromYear: Int?

	@EntityProperty(title: "Released Until", description: "The latest year it was released, as a four-digit year such as 2024. Leave empty for no limit.")
	var releasedUntilYear: Int?

	@EntityProperty(title: "Maximum Price", description: "The most it cost at launch, in whole units of the currency of the region picked in Settings, with no symbol or commas, such as 1500. Leave empty for no limit.")
	var maximumPrice: Int?

	@EntityProperty(title: "Spec", description: "The name of a spec to require, in plain English, such as refresh rate, weight, screen size, battery life or chip. Leave empty when the request doesn't mention a spec.")
	var spec: String?

	@EntityProperty(title: "Comparison", description: "How to compare the spec with the value, such as at least, at most, more than or equals. Use includes to look for a word inside a text spec.")
	var comparison: SpecComparison?

	@EntityProperty(title: "Value", description: "What to compare the spec with. For numbers use the digits only in the spec's own unit, such as 120 for Hz or 200 for grams. For yes or no specs use yes or no. For text use the word, such as OLED.")
	var value: String?

	var displayRepresentation: DisplayRepresentation {
		DisplayRepresentation(title: "\(summary)")
	}

	/// A sentence for the filter, such as "iPad, from 2021, up to A$1500, Max Refresh Rate at least 120".
	var summary: String {
		var parts = [kind?.title ?? "Any device"]
		if let releasedFromYear { parts.append("from \(releasedFromYear)") }
		if let releasedUntilYear { parts.append("until \(releasedUntilYear)") }
		if let maximumPrice { parts.append("up to \(Region.current.currencyPrefix)\(maximumPrice)") }
		if let spec { parts.append("\(spec) \(comparison?.rawValue ?? "equals") \(value ?? "")") }
		return parts.joined(separator: ", ")
	}
}

/// Works out which devices a filter picks. A device whose value is unknown is never picked, and is counted so the answer can say so.
@available(iOS 27.3, macOS 27.3, *)
nonisolated enum DeviceFiltering {
	struct Outcome {
		var devices: [Device] = []
		/// Devices left out because the catalogue doesn't know the value being asked about.
		var unknown = 0
		/// Why the filter can't be applied, when it can't.
		var problem: String?
		var property: Property?
	}

	static func apply(_ filter: DeviceFilter, in catalogue: Catalogue) -> Outcome {
		var outcome = Outcome()
		var candidates = catalogue.devices
		if let kind = filter.kind { candidates = candidates.filter { $0.category == kind.rawValue } }
		if let from = filter.releasedFromYear { candidates = candidates.filter { ($0.year ?? 0) >= from } }
		if let until = filter.releasedUntilYear { candidates = candidates.filter { $0.year.map { $0 <= until } ?? false } }
		if let limit = filter.maximumPrice {
			candidates = candidates.filter { device in
				guard let price = DeviceEntity.price(of: device) else {
					outcome.unknown += 1
					return false
				}
				return price <= Double(limit)
			}
		}
		if let name = filter.spec, !name.isEmpty {
			guard let property = SpecLookup.property(named: name, in: catalogue) else {
				outcome.problem = "The catalogue has no spec called \(name)."
				return outcome
			}
			outcome.property = property
			guard let comparison = filter.comparison, let wanted = filter.value else {
				outcome.problem = "I need both a comparison and a value for \(property.label)."
				return outcome
			}
			var unsupported = false
			candidates = candidates.filter { device in
				guard property.applies(to: device.category) else { return false }
				let rows = catalogue.rows(for: device).filter { $0.property.key == property.key }
				let known = rows.filter(\.isKnown)
				guard !known.isEmpty else {
					outcome.unknown += 1
					return false
				}
				var passed = false
				for row in known {
					switch test(row, comparison, wanted, catalogue) {
						case true?: passed = true
						case nil: unsupported = true
						case false?: break
					}
				}
				return passed
			}
			if unsupported {
				outcome.problem = "I can't compare \(property.label) with \(wanted) using that comparison."
				return outcome
			}
		}
		outcome.devices = candidates
		return outcome
	}

	/// Whether a known value passes, or nil when the comparison doesn't make sense for this kind of spec.
	private static func test(_ row: SpecRow, _ comparison: SpecComparison, _ wanted: String, _ catalogue: Catalogue) -> Bool? {
		switch row.property.type {
			case .number, .numbers, .money:
				guard let target = number(in: wanted) else { return nil }
				let values: [Double] = switch row.property.type {
					case .number, .numbers: row.numbers
					default: row.value.price.map { [$0] } ?? []
				}
				return values.contains { compare($0, comparison, target) }
			case .boolean:
				guard let value = row.value.bool, comparison == .equals else { return nil }
				let text = wanted.lowercased()
				if ["yes", "true", "has", "with"].contains(text) { return value }
				if ["no", "false", "without"].contains(text) { return !value }
				return nil
			case .text, .choice, .texts, .choices, .link, .links:
				let values = row.property.type == .link || row.property.type == .links
					? row.value.strings.map { catalogue.parts[$0]?.name ?? $0 }
					: row.value.strings
				let target = wanted.lowercased()
				switch comparison {
					case .equals: return values.contains { $0.lowercased() == target }
					case .contains: return values.contains { $0.lowercased().contains(target) }
					default: return nil
				}
			case .date, .resolution, .wirelessCharging:
				return nil
		}
	}

	private static func compare(_ value: Double, _ comparison: SpecComparison, _ target: Double) -> Bool {
		switch comparison {
			case .equals, .contains: value == target
			case .atLeast: value >= target
			case .atMost: value <= target
			case .greaterThan: value > target
			case .lessThan: value < target
		}
	}

	/// The first number in text such as "120", "120Hz" or "$1,500".
	private static func number(in text: String) -> Double? {
		var digits = ""
		for character in text {
			if character.isNumber || character == "." { digits.append(character) } else if character == "," { continue } else if !digits.isEmpty { break }
		}
		return Double(digits)
	}
}
