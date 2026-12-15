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

/// A photo of one finish. Usually `asset`, a copy in the app; otherwise `value`, a link to Apple's copy.
nonisolated struct DeviceImage: Decodable, Hashable, Identifiable, Sendable {
	/// The name of the finish it shows. An Apple Pencil, keyboard or accessory with one colour has none.
	let finish: String?
	let value: URL?
	let asset: String?
	let note: String?

	var id: String { asset ?? finish ?? "" }
}

nonisolated enum DeviceCategory: String, CaseIterable, Identifiable, Hashable, Codable, Sendable {
	case iphone, ipad, mac, watch, vision, airpods, homepod, appletv, homeview

	var id: Self { self }

	var title: String {
		switch self {
			case .iphone: "iPhone"
			case .ipad: "iPad"
			case .mac: "Mac"
			case .watch: "Watch"
			case .vision: "Vision"
			case .airpods: "AirPods"
			case .homepod: "HomePod"
			case .appletv: "Apple TV"
			case .homeview: "HomeView"
		}
	}

	var symbol: String {
		switch self {
			case .iphone: "iphone.gen3"
			case .ipad: "ipad.gen2"
			case .mac: "macbook.gen2"
			case .watch: "applewatch"
			case .vision: "visionpro"
			case .airpods: "airpodspro"
			case .homepod: "homepod"
			case .appletv: "appletv"
			case .homeview: "display"
		}
	}

	/// The name of a product family, such as "MacBook Air" for `macbook-air`.
	func familyTitle(_ line: String) -> String {
		switch (self, line) {
			case (.iphone, "standard"): "iPhone"
			case (.iphone, "mini"): "iPhone mini"
			case (.iphone, "plus"): "iPhone Plus"
			case (.iphone, "pro"): "iPhone Pro"
			case (.iphone, "pro-max"): "iPhone Pro Max"
			case (.iphone, "air"): "iPhone Air"
			case (.iphone, "duo"): "iPhone Duo"
			case (.iphone, "e"): "iPhone e"
			case (.iphone, "se"): "iPhone SE"
			case (.ipad, "standard"): "iPad"
			case (.ipad, "air"): "iPad Air"
			case (.ipad, "pro"): "iPad Pro"
			case (.ipad, "mini"): "iPad mini"
			case (.mac, "macbook-air"): "MacBook Air"
			case (.mac, "macbook-pro"): "MacBook Pro"
			case (.mac, "macbook-neo"): "MacBook Neo"
			case (.mac, "imac"): "iMac"
			case (.mac, "mac-mini"): "Mac mini"
			case (.mac, "mac-studio"): "Mac Studio"
			case (.mac, "mac-pro"): "Mac Pro"
			case (.watch, "series"): "Apple Watch Series"
			case (.watch, "ultra"): "Apple Watch Ultra"
			case (.watch, "se"): "Apple Watch SE"
			case (.vision, _): "Apple Vision Pro"
			case (.airpods, "standard"): "AirPods"
			case (.airpods, "pro"): "AirPods Pro"
			case (.airpods, "max"): "AirPods Max"
			case (.homepod, "standard"): "HomePod"
			case (.homepod, "mini"): "HomePod mini"
			case (.appletv, _): "Apple TV"
			case (.homeview, "standard"): "HomeView"
			case (.homeview, "wall-mount"): "HomeView Wall Mount"
			default: line
		}
	}

	/// The families in this kind of device, in the order they're listed, with any unrecognised ones last.
	func orderedFamilies(_ families: Set<String>) -> [String] {
		familyOrder.filter(families.contains) + families.subtracting(familyOrder).sorted()
	}

	var familyOrder: [String] {
		switch self {
			case .iphone: ["standard", "mini", "plus", "pro", "pro-max", "air", "duo", "e", "se"]
			case .ipad: ["pro", "air", "standard", "mini"]
			case .mac: ["macbook-air", "macbook-pro", "macbook-neo", "imac", "mac-mini", "mac-studio", "mac-pro"]
			case .watch: ["series", "ultra", "se"]
			case .vision: ["standard"]
			case .airpods: ["standard", "pro", "max"]
			case .homepod: ["standard", "mini"]
			case .appletv: ["standard"]
			case .homeview: ["standard", "wall-mount"]
		}
	}
}

nonisolated struct SizeGroup: Decodable, Hashable, Sendable {
	let id: String
	let name: String
	let label: String
	let order: Int?
}

/// One device entry in the catalogue, combining size options (such as Pro and Pro Max) when grouped.
nonisolated struct DeviceGroup: Hashable, Identifiable, Sendable {
	let id: String
	let name: String
	let variants: [Device]

	var primary: Device { variants[0] }
	var hasMultipleSizes: Bool { variants.count > 1 }
	var category: String { primary.category }
	var deviceCategory: DeviceCategory? { primary.deviceCategory }
	var family: String { primary.family }
	var released: String? { variants.compactMap(\.released).min() ?? primary.released }
	var year: Int? { variants.compactMap(\.year).min() ?? primary.year }
	var chipIDs: Set<String> { Set(variants.compactMap(\.chipID)) }
	var artSymbol: String { primary.artSymbol }

	func variant(id: String) -> Device? {
		variants.first { $0.id == id }
	}
}

nonisolated struct Device: Decodable, Hashable, Identifiable, Sendable {
	let id: String
	/// `iphone`, `ipad`, `mac`, `watch`, `vision`, `airpods`, `homepod`, `appletv` or `homeview`.
	let category: String
	let name: String
	/// Product family within the device category, such as `pro`, `macbook-air` or `series`.
	let line: String?
	let predecessor: String?
	let sizeGroup: SizeGroup?
	/// One photo for each finish.
	let images: [DeviceImage]?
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
	var deviceCategory: DeviceCategory? { DeviceCategory(rawValue: category) }
	var family: String { line ?? "standard" }
	var groupID: String { sizeGroup?.id ?? id }
	var sizeOrder: Int { sizeGroup?.order ?? Int.max }
	var sizeLabel: String? { sizeGroup?.label }
	var imageURL: URL? { images?.first?.value }
	var imageAsset: String? { images?.first?.asset }

	func image(for finish: String) -> DeviceImage? {
		images?.first { $0.finish == finish }
	}

	var artSymbol: String {
		switch (category, line ?? "") {
			case ("iphone", _):
				let cutout = screens.first?.specs["cutout"]?.value.strings ?? []
				if cutout.contains("Home Button Bezel") { return "iphone.gen1" }
				if cutout.contains("Notch") { return "iphone.gen2" }
				return "iphone.gen3"
			case ("ipad", _):
				let cutout = screens.first?.specs["cutout"]?.value.strings ?? []
				return cutout.contains("Home Button Bezel") ? "ipad.gen1" : "ipad.gen2"
			case ("mac", "imac"): return "desktopcomputer"
			case ("mac", "mac-mini"): return (year ?? 2024) >= 2024 ? "macmini.gen3" : "macmini.gen2"
			case ("mac", "mac-studio"): return "macstudio"
			case ("mac", "mac-pro"): return "macpro.gen3"
			case ("mac", _):
				let cutout = screens.first?.specs["cutout"]?.value.strings ?? []
				if cutout.contains("Bezel") { return "macbook.gen1" }
				if cutout.contains("Notch") { return "macbook.gen2" }
				let size = screens.first?.specs["screenSize"]?.value.number
				return size == 13.3 ? "macbook.gen1" : "macbook.gen2"
			case ("watch", _): return "applewatch"
			case ("vision", _): return "visionpro"
			case ("airpods", "max"): return "airpodsmax"
			case ("airpods", "pro"): return "airpodspro"
			case ("airpods", _): return "airpods.gen4"
			case ("homepod", _): return "homepod"
			case ("appletv", _): return "appletv"
			case ("homeview", _): return "display"
			default: return "iphone.gen3"
		}
	}

	var symbol: String { artSymbol }
}

nonisolated struct Part: Decodable, Hashable, Identifiable, Sendable {
	nonisolated enum Kind: String, Codable, CaseIterable, Identifiable {
		case chip, modem, wireless, ultraWideband, thermal, pencil, keyboard, band, accessory, airtag, display, remote

		static let chipKinds: [Kind] = [.chip, .modem, .wireless, .ultraWideband]
		static let accessoryKinds: [Kind] = [.keyboard, .pencil, .band, .accessory, .airtag, .display, .remote]
		static let defaultAccessoryKinds: [Kind] = [.keyboard, .pencil, .band]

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
				case .band: "Watch Bands"
				case .accessory: "Magic Accessories"
				case .airtag: "AirTags"
				case .display: "Displays"
				case .remote: "Apple TV Remotes"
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
				case .airtag: "airtag"
				case .display: "display"
				case .remote: "av.remote"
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
	/// Apple Pencils, keyboards and bands: Apple's colour names.
	let finishes: [Finish]?
	/// A photo of the part, for each colour it comes in. An Apple Pencil or accessory with one colour has a single photo with no finish.
	let images: [DeviceImage]?
	/// Bands only: every colour on the Bandbreite chart.
	let chart: BandChart?

	var imageAsset: String? { images?.first?.asset }
}
