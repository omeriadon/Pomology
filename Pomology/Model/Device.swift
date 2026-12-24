import Foundation

nonisolated struct Evidence: Decodable, Hashable, Sendable {
	let source: String
	let quote: String
}

nonisolated struct Source: Decodable, Hashable, Sendable {
	let title: String
	let publisher: String
	let url: URL
	/// The day it was last read, as `yyyy-MM-dd`.
	let checked: String?
}

/// Memory sizes that are only sold with some storage sizes, both in gigabytes.
nonisolated struct MemoryByStorage: Decodable, Hashable, Sendable {
	let memory: [Double]
	let storage: [Double]
	/// The version of the chip these come with, when that depends on storage too.
	let variant: String?
}

/// A value that differs in one region, and where it came from.
nonisolated struct RegionalValue: Decodable, Hashable, Sendable {
	let value: JSONValue
	let note: String?
	let evidence: [Evidence]?
}

/// One value and where it came from. A `null` value means unknown, never "no".
nonisolated struct Spec: Decodable, Hashable, Sendable {
	/// Already the one for the region picked when the file was read, so changing region reads the catalogue again.
	var value: JSONValue
	let variant: String?
	let note: String?
	let evidence: [Evidence]?
	/// On memory only, when the storage size decides which memory sizes are sold.
	var byStorage: [MemoryByStorage]?

	private enum CodingKeys: String, CodingKey {
		case value, variant, note, evidence, byStorage
		case unitedStates = "us"
	}

	init(value: JSONValue, variant: String? = nil, note: String? = nil, evidence: [Evidence]? = nil) {
		self.value = value
		self.variant = variant
		self.note = note
		self.evidence = evidence
	}

	init(from decoder: any Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		variant = try container.decodeIfPresent(String.self, forKey: .variant)
		let region = Region.current
		let regional = region == .unitedStates ? try container.decodeIfPresent(RegionalValue.self, forKey: .unitedStates) : nil
		if let regional {
			value = regional.value
			note = regional.note
			evidence = regional.evidence
		} else {
			let australian = try container.decodeIfPresent(JSONValue.self, forKey: .value) ?? .null
			// A price has no stand-in, so it's unknown where the region's own isn't recorded.
			let isAustralianPrice = if case let .object(prices) = australian { prices[Region.australia.currencyCode] != nil } else { false }
			value = region != .australia && isAustralianPrice ? .null : australian
			note = try container.decodeIfPresent(String.self, forKey: .note)
			evidence = try container.decodeIfPresent([Evidence].self, forKey: .evidence)
		}
		byStorage = try container.decodeIfPresent([MemoryByStorage].self, forKey: .byStorage)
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
	/// Set on a landmark, such as the first iPad without a Home button. Missing on everything else.
	let breakthrough: Bool?

	var isBreakthrough: Bool { breakthrough == true }
}

nonisolated struct Finish: Decodable, Hashable, Identifiable, Sendable {
	let id: String
	let name: String
	/// iPhones, iPads, Macs and Apple Watches only. AirPods, Apple Pencil and keyboard colours have none.
	let frame: String?
	let back: String?
	/// Its colours and materials, measured from its photo.
	var appearance: FinishAppearance?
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
	/// Legacy machines only: what the photo shows.
	let caption: String?

	var id: String { asset ?? value?.absoluteString ?? finish ?? "" }
}

/// Where one button, port, lens or sensor is on a device, in millimetres. The drawings on the device page are built from these.
nonisolated struct LayoutPart: Decodable, Hashable, Sendable {
	/// What it is, such as `volume-button`. The app skips the ones it doesn't know.
	let part: String
	/// The side it's on, seen facing that side.
	let face: String
	/// The state it's for, on a device that folds or has a case.
	let state: String?
	/// Its centre, from the left of the face.
	let x: Double?
	/// Its centre, from the top of the face, or from the hinge on the left and right of a MacBook.
	let y: Double?
	let width: Double?
	let height: Double?
	let radius: Double?
	/// How far it stands out from the face.
	let rise: Double?
	let dark: Bool?
	/// Its name, where that differs from one device to the next.
	let label: String?
	let source: String
	/// Measured from a drawing, 3D model or photo rather than printed by Apple.
	let estimated: Bool?
	let note: String?
}

nonisolated enum DeviceCategory: String, CaseIterable, Identifiable, Hashable, Codable, Sendable {
	case iphone, ipad, mac, watch, vision, airpods, ipod, homepod, appletv, homeview

	var id: Self { self }

	var title: String {
		switch self {
			case .iphone: String(localized: "iPhone")
			case .ipad: String(localized: "iPad")
			case .mac: String(localized: "Mac")
			case .watch: String(localized: "Watch")
			case .vision: String(localized: "Vision")
			case .airpods: String(localized: "AirPods")
			case .ipod: String(localized: "iPod")
			case .homepod: String(localized: "HomePod")
			case .appletv: String(localized: "Apple TV")
			case .homeview: String(localized: "HomeView")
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
			case .ipod: "ipod"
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
			case (.mac, "macbook"): "MacBook"
			case (.mac, "macbook-air"): "MacBook Air"
			case (.mac, "macbook-pro"): "MacBook Pro"
			case (.mac, "macbook-neo"): "MacBook Neo"
			case (.mac, "imac"): "iMac"
			case (.mac, "mac-mini"): "Mac mini"
			case (.mac, "mac-studio"): "Mac Studio"
			case (.mac, "mac-pro"): "Mac Pro"
			case (.mac, "xserve"): "Xserve"
			case (.watch, "series"): "Apple Watch Series"
			case (.watch, "ultra"): "Apple Watch Ultra"
			case (.watch, "se"): "Apple Watch SE"
			case (.vision, _): "Apple Vision Pro"
			case (.airpods, "standard"): "AirPods"
			case (.airpods, "pro"): "AirPods Pro"
			case (.airpods, "max"): "AirPods Max"
			case (.ipod, "touch"): "iPod touch"
			case (.ipod, "classic"): "iPod"
			case (.ipod, "mini"): "iPod mini"
			case (.ipod, "nano"): "iPod nano"
			case (.ipod, "shuffle"): "iPod shuffle"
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
			case .mac: ["macbook-air", "macbook-pro", "macbook-neo", "macbook", "imac", "mac-mini", "mac-studio", "mac-pro", "xserve"]
			case .watch: ["series", "ultra", "se"]
			case .vision: ["standard"]
			case .airpods: ["standard", "pro", "max"]
			case .ipod: ["touch", "classic", "mini", "nano", "shuffle"]
			case .homepod: ["standard", "mini"]
			case .appletv: ["standard"]
			case .homeview: ["standard", "wall-mount"]
		}
	}
}

nonisolated struct VariantGroup: Decodable, Hashable, Sendable {
	/// Shared identifier across all variants of the same device.
	let id: String
	/// Combined name shown in a list when variants are grouped together.
	let name: String
	/// Short name for this specific variant, such as "14-inch, M5 Pro" or "46mm".
	let label: String
}

nonisolated struct Device: Decodable, Hashable, Identifiable, Sendable {
	let id: String
	/// `iphone`, `ipad`, `mac`, `watch`, `vision`, `airpods`, `ipod`, `homepod`, `appletv` or `homeview`.
	let category: String
	let name: String
	/// Product family within the device category, such as `pro`, `macbook-air` or `series`.
	let line: String
	let predecessor: String?
	/// Present when this device is one variant of a multi-variant product (such as sizes or chip tiers).
	let variantGroup: VariantGroup?
	/// One photo for each finish.
	var images: [DeviceImage]?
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
	/// Where its buttons, ports and cameras are.
	let layout: [LayoutPart]?
	let finishes: [Finish]
	let wikipedia: WikipediaExcerpt?

	var released: String? { specs["released"]?.value.string }
	var year: Int? { released.flatMap { Int($0.prefix(4)) } }
	var chipID: String? { specs["chip"]?.value.string }
	/// Such as iPad Pro (M5), whose larger storage sizes have another CPU core.
	var chipVersionDependsOnStorage: Bool { Set((specs["ram"]?.byStorage ?? []).compactMap(\.variant)).count > 1 }
	/// `nil` for kinds of device the catalogue doesn't record it for, such as AirPods.
	var supportsAppleIntelligence: Bool? { specs["appleIntelligence"]?.value.bool }
	var deviceCategory: DeviceCategory? { DeviceCategory(rawValue: category) }
	var family: String { line }
	var imageURL: URL? { images?.first?.value }
	var imageAsset: String? { images?.first?.asset }

	func image(for finish: String) -> DeviceImage? {
		images?.first { $0.finish == finish }
	}

	var artSymbol: String {
		switch (category, line) {
			case ("iphone", _):
				switch screens.first?.specs["cutout"]?.value.string {
					case "Square Display": return "iphone.gen1"
					case "Notch", "Smaller Notch": return "iphone.gen2"
					default: return "iphone.gen3"
				}
			case ("ipad", _):
				let cutout = screens.first?.specs["cutout"]?.value.string
				return cutout == "Home Button" ? "ipad.gen1" : "ipad.gen2"
			case ("mac", "imac"): return "desktopcomputer"
			case ("mac", "mac-mini"): return (year ?? 2024) >= 2024 ? "macmini.gen3" : "macmini.gen2"
			case ("mac", "mac-studio"): return "macstudio"
			case ("mac", "xserve"): return "server.rack"
			case ("mac", "mac-pro"):
				if name.hasPrefix("Mac Pro (Rack") { return "macpro.gen3.server" }
				switch year ?? 2019 {
					case ..<2013: return "macpro.gen1"
					case ..<2019: return "macpro.gen2"
					default: return "macpro.gen3"
				}
			case ("mac", _):
				switch screens.first?.specs["cutout"]?.value.string {
					case "None": return "macbook.gen1"
					case "Notch", "Dynamic Island": return "macbook.gen2"
					default: break
				}
				let size = screens.first?.specs["screenSize"]?.value.number
				return size == 13.3 ? "macbook.gen1" : "macbook.gen2"
			case ("watch", _): return "applewatch"
			case ("vision", _): return "visionpro"
			case ("airpods", "max"): return "airpodsmax"
			case ("airpods", "pro"): return "airpodspro"
			case ("airpods", _): return "airpods.gen4"
			case ("ipod", "touch"): return "ipodtouch"
			case ("ipod", "shuffle"): return "ipodshuffle.gen4"
			case ("ipod", _): return "ipod"
			case ("homepod", "mini"): return "homepodmini"
			case ("homepod", _): return "homepod"
			case ("appletv", _): return "appletv"
			case ("homeview", _): return "display"
			default: return "iphone.gen3"
		}
	}

	var symbol: String { artSymbol }

	var frontCameras: [SpecGroup] {
		cameras.filter { $0.id.hasPrefix("front") || $0.specs["cameraPosition"]?.value.string == "Front" }
	}

	var rearCameras: [SpecGroup] {
		cameras.filter { !$0.id.hasPrefix("front") && $0.specs["cameraPosition"]?.value.string != "Front" }
	}

	var frontCamera: SpecGroup? {
		frontCameras.first
	}

	var supportsMacroPhotography: Bool {
		specs["macro"]?.value.bool == true
	}

	/// Folder name under `Assets/Photos/Devices/` for this device's category.
	var photoCategoryFolder: String {
		switch category {
			case "iphone": "iPhone"
			case "ipad": "iPad"
			case "mac": "Mac"
			case "watch": "Watch"
			case "vision": "Vision"
			case "airpods": "AirPods"
			case "ipod": "iPod"
			case "homepod": "HomePod"
			case "appletv": "Apple TV"
			case "homeview": "HomeView"
			default: category
		}
	}

	/// Asset folder for this device's photos, matching `images[0].asset` when present.
	var photoAssetFolder: String {
		if let asset = images?.first?.asset, let slash = asset.lastIndex(of: "/") {
			return String(asset[..<slash])
		}
		return "Devices/\(photoCategoryFolder)/\(name)"
	}

	var rearCameraAsset: String {
		"\(photoAssetFolder)/Camera"
	}

	var frontCameraAsset: String {
		"\(photoAssetFolder)/Front"
	}

	/// Marketing name for a camera lens, applying Apple's naming (e.g. 18MP Centre Stage, 48MP Fusion Telephoto).
	func cameraLabel(for camera: SpecGroup) -> String {
		let mp = camera.specs["megapixels"]?.value.number
		let mpText = mp.map { "\($0.formatted(.number.precision(.fractionLength(0 ... 1))))MP" }

		if camera.id.hasPrefix("front") || camera.specs["cameraPosition"]?.value.string == "Front" {
			if let mp, mp == 18 {
				return "18MP Centre Stage"
			}
			return mpText ?? camera.name
		}

		let isFusionEra = category == "iphone" && (year ?? 0) >= 2024
		let isFusionUltraWide = category == "iphone" && (year ?? 0) >= 2025 && (line == "pro" || line == "pro-max" || line == "duo")
		let isTriple48Fusion = category == "iphone" && (year ?? 0) >= 2025 && (line == "pro" || line == "pro-max")

		switch camera.id {
			case "main":
				if let mpText {
					if isFusionEra, mp == 48 {
						return rearCameras.count > 1 ? "\(mpText) Fusion Main" : "\(mpText) Fusion"
					}
					return "\(mpText) \(camera.name)"
				}
				return camera.name
			case "ultra-wide":
				if let mpText {
					if isFusionUltraWide, mp == 48 {
						return "\(mpText) Fusion Ultra Wide"
					}
					return "\(mpText) Ultra Wide"
				}
				return "Ultra Wide"
			case "telephoto":
				if let mpText {
					if isTriple48Fusion, mp == 48 {
						return "\(mpText) Fusion Telephoto"
					}
					return "\(mpText) Telephoto"
				}
				return "Telephoto"
			default:
				if let mpText {
					return "\(mpText) \(camera.name)"
				}
				return camera.name
		}
	}
}

nonisolated struct Part: Decodable, Hashable, Identifiable, Sendable {
	nonisolated enum Kind: String, Codable, CaseIterable, Identifiable {
		case chip, modem, wireless, ultraWideband, thermal, pencil, keyboard, band, accessory, airtag, display, remote, charger, legacy

		static let chipKinds: [Kind] = [.chip, .modem, .wireless, .ultraWideband]
		static let accessoryKinds: [Kind] = [.keyboard, .pencil, .band, .airtag, .display, .remote, .charger]
		static let defaultAccessoryKinds: [Kind] = [.keyboard, .pencil, .band]
		/// What can be owned and bookmarked. Legacy machines aren't accessories, but they can be saved the same way.
		static let savableKinds: [Kind] = accessoryKinds + [.legacy]

		/// The kind saved under a name, including names used before two kinds were folded into others. Saved tabs,
		/// shared links and downloads already on a device can still use them.
		init?(savedName: String) {
			switch savedName {
				case "magsafe": self = .charger
				case "airport": self = .legacy
				default: self.init(rawValue: savedName)
			}
		}

		init(from decoder: any Decoder) throws {
			let container = try decoder.singleValueContainer()
			let name = try container.decode(String.self)
			guard let kind = Kind(savedName: name) else {
				throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown kind of part: \(name)")
			}
			self = kind
		}

		var id: Self { self }

		/// The sidebar item this kind is listed under. Magic Keyboards, mice and trackpads share one with the other keyboards.
		var sidebarKind: Kind { self == .accessory ? .keyboard : self }

		var title: String {
			switch self {
				case .chip: String(localized: "Chips")
				case .modem: String(localized: "Modems")
				case .wireless: String(localized: "Wireless Chips")
				case .ultraWideband: String(localized: "Ultra Wideband Chips")
				case .thermal: String(localized: "Thermal Management")
				case .pencil: String(localized: "Apple Pencils")
				case .keyboard: String(localized: "Input Devices")
				case .band: String(localized: "Watch Bands")
				case .accessory: String(localized: "Magic Accessories")
				case .airtag: String(localized: "AirTags")
				case .display: String(localized: "Displays")
				case .remote: String(localized: "Apple TV Remotes")
				case .charger: String(localized: "Chargers & Cables")
				case .legacy: String(localized: "Legacy")
			}
		}

		/// What one of them is called, for its share card.
		var singularTitle: String {
			switch self {
				case .chip: String(localized: "SoC")
				case .modem: String(localized: "Modem")
				case .wireless: String(localized: "Wireless Chip")
				case .ultraWideband: String(localized: "Ultra Wideband Chip")
				case .pencil: String(localized: "Apple Pencil")
				case .keyboard: String(localized: "Input Device")
				case .band: String(localized: "Watch Band")
				case .accessory: String(localized: "Magic Accessory")
				case .airtag: String(localized: "AirTag")
				case .display: String(localized: "Display")
				case .remote: String(localized: "Apple TV Remote")
				case .charger: String(localized: "Charging Accessory")
				case .thermal, .legacy: title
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
				case .band: "applewatch.side.right"
				case .accessory: "puzzlepiece"
				case .airtag: "airtag"
				case .display: "display"
				case .remote: "appletvremote.gen4"
				case .charger: "powerplug"
				case .legacy: "macintosh.classic"
			}
		}
	}

	let id: String
	let type: Kind
	let name: String
	/// On a legacy machine, the paragraph on its page.
	let summary: String
	/// Legacy machines only: the heading it's listed under, such as Macintosh.
	let family: String?
	let predecessor: String?
	let siblings: [String]?
	var sources: [String: Source]
	let specs: [String: Spec]
	let variants: [SpecGroup]?
	/// Apple Pencils, keyboards and bands: Apple's colour names.
	let finishes: [Finish]?
	/// A photo of the part, for each colour it comes in. An Apple Pencil or accessory with one colour has a single photo with no finish.
	/// A legacy machine can have several, such as its front and back.
	var images: [DeviceImage]?
	/// Bands only: every colour on the Bandbreite chart.
	var chart: BandChart?

	var imageAsset: String? { images?.first?.asset }
	func imageAsset(for finish: Finish?) -> String? {
		finish.flatMap { finish in images?.first { $0.finish == finish.name }?.asset } ?? imageAsset
	}

	/// The colours there's a photo of. More than one is a choice on the part's page.
	var pictured: [Finish] {
		(finishes ?? []).filter { finish in images?.contains { $0.finish == finish.name && $0.asset != nil } == true }
	}

	/// When it went on sale, for the parts that are sold on their own.
	var released: String? { specs["productReleased"]?.value.string }
	var year: Int? { released.flatMap { Int($0.prefix(4)) } }
}
