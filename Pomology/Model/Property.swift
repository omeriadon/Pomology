import Foundation

/// One kind of spec, such as weight or refresh rate, as listed in `properties.json`.
nonisolated struct Property: Decodable, Hashable, Identifiable, Sendable {
	enum Kind: String, Decodable {
		case number, numbers, boolean, text, texts, choice, choices, date, money, resolution, link, links
	}

	enum Scope: String, Decodable {
		case device, screen, camera, chip
	}

	enum Level: String, Decodable {
		case simple, advanced
	}

	enum Better: String, Decodable {
		case higher, lower
	}

	let key: String
	let label: String
	let type: Kind
	let scope: Scope
	let section: String
	let level: Level
	let better: Better?
	let unit: String?
	let options: [String]?
	let help: String?

	var id: String { key }
}

nonisolated struct PropertySection: Decodable, Hashable, Identifiable, Sendable {
	let id: String
	let title: String
	let symbol: String
}

nonisolated struct PropertyList: Decodable, Sendable {
	let sections: [PropertySection]
	let properties: [Property]
}
