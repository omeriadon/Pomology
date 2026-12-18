import Foundation

/// One limit in the Spec Finder, such as weight at most 200 g or USB-C as the connector.
nonisolated struct SpecRequirement: Identifiable, Hashable, Sendable {
	enum Comparison: String, CaseIterable, Identifiable, Hashable, Sendable {
		case atLeast, atMost

		var id: Self { self }

		var title: String {
			switch self {
				case .atLeast: "At least"
				case .atMost: "At most"
			}
		}
	}

	let id = UUID()
	let key: String
	var comparison: Comparison
	/// The limit for a number, in the units shown to the person. Nil until they type one.
	var number: Double?
	/// For a yes or no spec, which answer a device needs.
	var flag = true
	/// For a text spec, the value a device needs. Empty means any value.
	var text = ""

	init(property: Property) {
		key = property.key
		comparison = property.better == .lower ? .atMost : .atLeast
	}
}

/// What the Spec Finder can ask about: every spec that some device has a known value for, and the values found for each.
nonisolated struct SpecFinderIndex: Sendable {
	/// How the finder treats each kind of property.
	enum Input: Hashable, Sendable {
		case number, flag, pick, text, year
	}

	/// The properties a device can be filtered by, in the order of `properties.json`.
	let properties: [Property]
	/// The kinds of device that have a known value, by property key.
	let categories: [String: Set<String>]
	/// The values a device can have, by property key, for text properties with a short list of them.
	let choices: [String: [String]]
	/// Every device's known rows, by device and then by property key.
	private let rows: [String: [String: [SpecRow]]]
	private let parts: [String: Part]

	/// Text properties with more values than this get a text field instead of a list.
	private static let choiceLimit = 40

	init(catalogue: Catalogue) {
		var rows: [String: [String: [SpecRow]]] = [:]
		var categories: [String: Set<String>] = [:]
		var values: [String: Set<String>] = [:]

		for device in catalogue.devices {
			var byKey: [String: [SpecRow]] = [:]
			for row in catalogue.rows(for: device) where row.isKnown && Self.input(for: row.property) != nil {
				let key = row.property.key
				byKey[key, default: []].append(row)
				categories[key, default: []].insert(device.category)
				if Self.input(for: row.property) == .pick || Self.input(for: row.property) == .text {
					values[key, default: []].formUnion(Self.strings(in: row, parts: catalogue.parts))
				}
			}
			rows[device.id] = byKey
		}

		self.rows = rows
		self.categories = categories
		parts = catalogue.parts
		properties = catalogue.properties.filter { categories[$0.key] != nil }
		choices = values.reduce(into: [:]) { result, entry in
			guard entry.value.count <= Self.choiceLimit else { return }
			result[entry.key] = entry.value.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
		}
	}

	/// How the finder asks about a property, or nil when it can't filter by it.
	static func input(for property: Property) -> Input? {
		switch property.type {
			case .number, .numbers, .money: .number
			case .boolean: .flag
			case .choice, .choices: .pick
			case .text, .texts, .link, .links: .text
			case .date: .year
			case .resolution, .wirelessCharging: nil
		}
	}

	/// How the finder asks about this property here: as a list when its values are few, otherwise as text.
	func input(for property: Property) -> Input? {
		let input = Self.input(for: property)
		if input == .text, choices[property.key] != nil { return .pick }
		return input
	}

	/// The devices that meet every requirement. A device whose value is unknown, or that doesn't have the spec at all, doesn't.
	/// A requirement with no limit set yet only asks that the device has the spec.
	func devices(
		from devices: [Device],
		meeting requirements: [SpecRequirement],
		units: UnitSystem
	) -> [Device] {
		devices.filter { device in
			let byKey = rows[device.id] ?? [:]
			return requirements.allSatisfy { requirement in
				let known = byKey[requirement.key] ?? []
				return known.contains { passes($0, requirement, units: units) }
			}
		}
	}

	/// The unit a number is typed in, such as g or oz, following the units setting.
	static func unit(for property: Property, units: UnitSystem) -> String? {
		guard let unit = property.unit else {
			return property.type == .money ? "A$" : nil
		}
		return units.convert(1, from: unit).unit
	}

	private func passes(_ row: SpecRow, _ requirement: SpecRequirement, units: UnitSystem) -> Bool {
		let property = row.property
		switch Self.input(for: property) {
			case .number, .year:
				guard let limit = requirement.number else { return true }
				return Self.numbers(in: row, units: units).contains { value in
					switch requirement.comparison {
						case .atLeast: value >= limit
						case .atMost: value <= limit
					}
				}
			case .flag:
				return row.value.bool == requirement.flag
			case .pick, .text:
				let wanted = requirement.text.trimmingCharacters(in: .whitespaces).lowercased()
				guard !wanted.isEmpty else { return true }
				let values = Self.strings(in: row, parts: parts).map { $0.lowercased() }
				if choices[property.key] != nil {
					return values.contains(wanted)
				}
				return values.contains { $0.contains(wanted) }
			case nil:
				return false
		}
	}

	private static func numbers(in row: SpecRow, units: UnitSystem) -> [Double] {
		let property = row.property
		let raw: [Double] = switch property.type {
			case .number:
				row.value.number.map { [$0] } ?? []
			case .numbers:
				row.value.numbers
			case .money:
				if case let .object(prices) = row.value, let aud = prices["AUD"]?.number {
					[aud]
				} else {
					[]
				}
			case .date:
				row.value.string.flatMap { Double($0.prefix(4)) }.map { [$0] } ?? []
			default:
				[]
		}
		guard let unit = property.unit else { return raw }
		return raw.map { units.convert($0, from: unit).value }
	}

	/// The text values in a row, with linked parts shown by name.
	private static func strings(in row: SpecRow, parts: [String: Part]) -> [String] {
		switch row.property.type {
			case .link, .links:
				row.value.strings.map { parts[$0]?.name ?? $0 }
			default:
				row.value.strings
		}
	}
}
