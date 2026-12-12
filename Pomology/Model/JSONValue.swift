import Foundation

/// Any value a catalogue file can hold. `properties.json` says what it means.
nonisolated enum JSONValue: Decodable, Hashable, Sendable {
	case null
	case bool(Bool)
	case number(Double)
	case string(String)
	case array([JSONValue])
	case object([String: JSONValue])

	init(from decoder: any Decoder) throws {
		let container = try decoder.singleValueContainer()
		if container.decodeNil() {
			self = .null
		} else if let value = try? container.decode(Bool.self) {
			self = .bool(value)
		} else if let value = try? container.decode(Double.self) {
			self = .number(value)
		} else if let value = try? container.decode(String.self) {
			self = .string(value)
		} else if let value = try? container.decode([JSONValue].self) {
			self = .array(value)
		} else {
			self = .object(try container.decode([String: JSONValue].self))
		}
	}

	var number: Double? { if case .number(let value) = self { value } else { nil } }
	var string: String? { if case .string(let value) = self { value } else { nil } }
	var bool: Bool? { if case .bool(let value) = self { value } else { nil } }

	/// The strings in a list, or a single string as a list of one.
	var strings: [String] {
		switch self {
		case .string(let value): [value]
		case .array(let values): values.compactMap(\.string)
		default: []
		}
	}

	var numbers: [Double] {
		switch self {
		case .number(let value): [value]
		case .array(let values): values.compactMap(\.number)
		default: []
		}
	}
}
