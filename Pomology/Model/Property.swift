import Foundation

/// One kind of spec, such as weight or refresh rate, as listed in `properties.json`.
nonisolated struct Property: Decodable, Hashable, Identifiable, Sendable {
	enum Kind: String, Decodable {
		case number, numbers, boolean, text, texts, choice, choices, date, money, resolution, wirelessCharging, link, links
	}

	enum Scope: String, Decodable {
		case device, screen, camera, chip, pencil, keyboard, configuration, band
		/// An AirTag's own hardware.
		case airtag
		/// An Apple display's own hardware.
		case display
		/// An Apple TV remote's own hardware.
		case remote
		/// What an accessory such as AirPods or a Magic Mouse has, such as how it connects.
		case accessory
		/// One of an Apple Watch's cases, such as aluminium GPS.
		case watchCase = "case"
		/// What any Apple Pencil or keyboard sold on its own has, such as its release date and price.
		case product
		/// One of an AirPods model's charging cases, such as the USB-C case.
		case chargingCase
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
	/// The kinds of device this property applies to. `nil` means every kind.
	let categories: [String]?
	/// For Macs, the form factors this property applies to. `nil` means every Mac.
	let formFactors: [String]?

	var id: String { key }

	func applies(to category: String) -> Bool {
		categories?.contains(category) ?? true
	}
}

nonisolated struct PropertySection: Decodable, Hashable, Identifiable, Sendable {
	let id: String
	let title: String
	let symbol: String

	/// The heading over these specs for some devices. iPhones have sensors here but no health features.
	func title(for devices: [Device]) -> String {
		id == "health" && !devices.isEmpty && devices.allSatisfy { $0.category == "iphone" } ? "Sensors" : title
	}
}

nonisolated struct PropertyList: Decodable, Sendable {
	let sections: [PropertySection]
	let properties: [Property]
}
