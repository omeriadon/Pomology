import Foundation

nonisolated struct Evidence: Decodable, Hashable, Sendable {
	let source: String
	let quote: String
}

nonisolated struct Source: Decodable, Hashable, Sendable {
	let title: String
	let publisher: String
	let url: URL
}

/// One value and where it came from. A `null` value means unknown, never "no".
nonisolated struct Spec: Decodable, Hashable, Sendable {
	let value: JSONValue
	let variant: String?
	let note: String?
	let evidence: [Evidence]?

	private enum CodingKeys: String, CodingKey {
		case value, variant, note, evidence
	}

	init(from decoder: any Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		value = try container.decodeIfPresent(JSONValue.self, forKey: .value) ?? .null
		variant = try container.decodeIfPresent(String.self, forKey: .variant)
		note = try container.decodeIfPresent(String.self, forKey: .note)
		evidence = try container.decodeIfPresent([Evidence].self, forKey: .evidence)
	}
}

/// A named set of specs inside a device or part: a screen, a camera or a chip version.
nonisolated struct SpecGroup: Decodable, Hashable, Identifiable, Sendable {
	let id: String
	let name: String
	let specs: [String: Spec]
}

nonisolated struct Change: Decodable, Hashable, Sendable {
	let symbol: String
	let text: String
}

nonisolated struct Finish: Decodable, Hashable, Identifiable, Sendable {
	let id: String
	let name: String
	/// iPhones, iPads, Macs and Apple Watches only. AirPods, Apple Pencil and keyboard colours have none.
	let frame: String?
	let back: String?
}

nonisolated struct WikipediaExcerpt: Decodable, Hashable, Sendable {
	let text: String
	let url: URL
	let revision: URL
}

nonisolated struct Device: Decodable, Hashable, Identifiable, Sendable {
	let id: String
	/// `iphone`, `ipad`, `mac`, `watch` or `airpods`.
	let category: String
	let name: String
	/// Internal grouping, such as `pro`, `mac-mini` or `max`. Never shown.
	let line: String?
	let predecessor: String?
	let sources: [String: Source]
	let whatChanged: [Change]
	let notes: String?
	let specs: [String: Spec]
	let screens: [SpecGroup]
	let cameras: [SpecGroup]
	/// Macs only: one entry for each version of the chip the Mac is sold with.
	let configurations: [SpecGroup]?
	/// Apple Watches only: one entry for each case material and connectivity sold in this size.
	let cases: [SpecGroup]?
	/// AirPods only: one entry for each charging case these AirPods have been sold with.
	let chargingCases: [SpecGroup]?
	let finishes: [Finish]
	let wikipedia: WikipediaExcerpt?

	var released: String? { specs["released"]?.value.string }
	var year: Int? { released.flatMap { Int($0.prefix(4)) } }
	var chipID: String? { specs["chip"]?.value.string }
	var symbol: String {
		switch (category, line ?? "") {
		case ("ipad", _): "ipad"
		case ("mac", "imac"): "desktopcomputer"
		case ("mac", "mac-mini"): "macmini"
		case ("mac", "mac-studio"): "macstudio"
		case ("mac", "mac-pro"): "macpro.gen3"
		case ("mac", _): "laptopcomputer"
		case ("watch", _): "applewatch"
		case ("airpods", "max"): "airpodsmax"
		case ("airpods", "pro"): "airpodspro"
		case ("airpods", _): "airpods"
		default: "iphone"
		}
	}
}

nonisolated struct Part: Decodable, Hashable, Identifiable, Sendable {
	enum Kind: String, Decodable, CaseIterable, Identifiable {
		case chip, modem, wireless, ultraWideband, thermal, pencil, keyboard, band, accessory

		var id: Self { self }

		var title: String {
			switch self {
			case .chip: "Chips"
			case .modem: "Modems"
			case .wireless: "Wireless Chips"
			case .ultraWideband: "Ultra Wideband Chips"
			case .thermal: "Thermal Management"
			case .pencil: "Apple Pencils"
			case .keyboard: "Keyboards"
			case .band: "Bands"
			case .accessory: "Accessories"
			}
		}

		var symbol: String {
			switch self {
			case .chip: "cpu"
			case .modem: "cellularbars"
			case .wireless: "wifi"
			case .ultraWideband: "dot.radiowaves.left.and.right"
			case .thermal: "thermometer.medium"
			case .pencil: "applepencil"
			case .keyboard: "keyboard"
			case .band: "applewatch"
			case .accessory: "puzzlepiece"
			}
		}
	}

	let id: String
	let type: Kind
	let name: String
	let summary: String
	let predecessor: String?
	let siblings: [String]?
	let sources: [String: Source]
	let specs: [String: Spec]
	let variants: [SpecGroup]?
	/// Apple Pencils and keyboards only: Apple's colour names.
	let finishes: [Finish]?
}
