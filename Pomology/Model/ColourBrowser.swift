import Foundation

/// Broad colour families for grouping Apple's hardware finishes.
nonisolated enum ShadeFamily: String, CaseIterable, Identifiable, Hashable, Sendable {
	case silverAndWhite
	case blackAndGrey
	case titaniumAndNatural
	case goldAndStarlight
	case redAndPink
	case yellowAndOrange
	case green
	case blue
	case purple

	var id: Self { self }

	var title: String {
		switch self {
			case .silverAndWhite: String(localized: "Silver & White")
			case .blackAndGrey: String(localized: "Black & Space Grey")
			case .titaniumAndNatural: String(localized: "Titanium & Natural")
			case .goldAndStarlight: String(localized: "Gold & Starlight")
			case .redAndPink: String(localized: "Red & Pink")
			case .yellowAndOrange: String(localized: "Yellow & Orange")
			case .green: String(localized: "Green")
			case .blue: String(localized: "Blue")
			case .purple: String(localized: "Purple")
		}
	}

	/// A representative swatch colour for filter pills and section headers.
	var representativeHex: UInt32 {
		switch self {
			case .silverAndWhite: 0xD8DADF
			case .blackAndGrey: 0x3A3B3E
			case .titaniumAndNatural: 0xA6A198
			case .goldAndStarlight: 0xE4C696
			case .redAndPink: 0xD92B2B
			case .yellowAndOrange: 0xF07832
			case .green: 0x5EA870
			case .blue: 0x3A6EA5
			case .purple: 0x9E84C2
		}
	}

	/// Whether finishes in this shade read best sorted by lightness rather than hue.
	var sortsByLightness: Bool {
		switch self {
			case .silverAndWhite, .blackAndGrey, .titaniumAndNatural, .goldAndStarlight: true
			case .redAndPink, .yellowAndOrange, .green, .blue, .purple: false
		}
	}

	/// Classifies an sRGB colour into a shade family using its HSL components and chroma.
	static func classify(hex: UInt32) -> ShadeFamily {
		let (hue, saturation, lightness, chroma) = ColourSwatch.hsl(of: hex)

		// Bright, low-chroma finishes sit in Silver & White.
		if chroma < 0.055, lightness >= 0.72 {
			return .silverAndWhite
		}
		// Remaining low-chroma / achromatic finishes split between Silver & White, Titanium & Natural and Black & Space Grey.
		if chroma < 0.065 || saturation < 0.10 {
			if lightness >= 0.72 {
				return .silverAndWhite
			}
			if (25 ... 55).contains(hue), lightness >= 0.50, chroma >= 0.03 {
				return .titaniumAndNatural
			}
			return .blackAndGrey
		}
		// Pale warm off-whites such as Starlight have high HSL saturation despite low chroma.
		if lightness >= 0.84, (25 ... 58).contains(hue), chroma < 0.14 {
			return .goldAndStarlight
		}

		if hue < 16 || hue >= 330 {
			return .redAndPink
		}
		if hue < 48 {
			if saturation >= 0.70, hue < 34 {
				return .yellowAndOrange
			}
			if saturation < 0.35, (0.50 ..< 0.72).contains(lightness) {
				return .titaniumAndNatural
			}
			return .goldAndStarlight
		}
		if hue < 72 {
			return .yellowAndOrange
		}
		if hue < 168 {
			return .green
		}
		if hue < 252 {
			return .blue
		}
		if hue < 312 {
			return .purple
		}
		return .redAndPink
	}
}

/// An sRGB swatch colour for a hardware finish, along with its HSL metrics and shade family.
nonisolated struct ColourSwatch: Hashable, Sendable {
	let hex: UInt32

	var hexString: String {
		let raw = String(hex, radix: 16, uppercase: true)
		return "#" + String(repeating: "0", count: max(0, 6 - raw.count)) + raw
	}

	var hsl: (hue: Double, saturation: Double, lightness: Double, chroma: Double) {
		Self.hsl(of: hex)
	}

	var shade: ShadeFamily {
		ShadeFamily.classify(hex: hex)
	}

	/// Computes HSL `(hue 0..<360, saturation 0...1, lightness 0...1, chroma 0...1)` from a 24-bit sRGB hex value.
	static func hsl(of hex: UInt32) -> (hue: Double, saturation: Double, lightness: Double, chroma: Double) {
		let red = Double((hex >> 16) & 0xFF) / 255.0
		let green = Double((hex >> 8) & 0xFF) / 255.0
		let blue = Double(hex & 0xFF) / 255.0

		let maximum = max(red, green, blue)
		let minimum = min(red, green, blue)
		let chroma = maximum - minimum
		let lightness = (maximum + minimum) / 2.0

		guard chroma > 0 else {
			return (0, 0, lightness, 0)
		}

		let denominator = 1.0 - abs(2.0 * lightness - 1.0)
		let saturation = denominator > 0 ? min(1.0, chroma / denominator) : 0

		var hue = if maximum == red {
			60.0 * (((green - blue) / chroma).truncatingRemainder(dividingBy: 6.0))
		} else if maximum == green {
			60.0 * (((blue - red) / chroma) + 2.0)
		} else {
			60.0 * (((red - green) / chroma) + 4.0)
		}
		if hue < 0 { hue += 360.0 }
		return (hue, saturation, lightness, chroma)
	}

	/// Returns the representative swatch for a catalogue finish name.
	static func swatch(forFinishName name: String) -> ColourSwatch {
		let normalised = Self.normaliseName(name)
		if let exact = knownHexes[normalised] {
			return ColourSwatch(hex: exact)
		}
		let lower = normalised.lowercased()
		for entry in fallbackKeywords where lower.contains(entry.word) {
			return ColourSwatch(hex: entry.hex)
		}
		return ColourSwatch(hex: 0x8E8E93)
	}

	/// Unifies US/AU spelling variants so identical finishes share a single group.
	static func normaliseName(_ name: String) -> String {
		let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
		return trimmed == "Space Gray" ? "Space Grey" : trimmed
	}

	private static let knownHexes: [String: UInt32] = [
		"(PRODUCT)RED": 0xD92B2B,
		"(RED)": 0xD92B2B,
		"Red": 0xD92B2B,
		"Alpine Green": 0x4F6B50,
		"Aluminium": 0xC8CCD0,
		"Black": 0x1D1D1F,
		"Black & Slate": 0x2B2E34,
		"Black Titanium": 0x2C2C2E,
		"Blue": 0x3A6EA5,
		"Blue Titanium": 0x3D4C5E,
		"Blush": 0xF2C2C8,
		"Burgundy": 0x6E2634,
		"Citrus": 0xE6DF4E,
		"Cloud White": 0xF4F4F2,
		"Coral": 0xFF6B53,
		"Cosmic Orange": 0xE86C2C,
		"Dark Bronze": 0x6B513E,
		"Deep Blue": 0x213B66,
		"Deep Purple": 0x5B4B6B,
		"Desert Titanium": 0xC4A78B,
		"Glacier": 0xB8D0E0,
		"Gold": 0xE4C696,
		"Gold Stainless Steel": 0xDFBD87,
		"Graphite": 0x4E4F54,
		"Green": 0xA8C8B0,
		"Grey Ceramic": 0x7A7C80,
		"Indigo": 0x3E457A,
		"Jet Black": 0x0B0B0D,
		"Lavender": 0xC9BFE0,
		"Light Gold": 0xEAD7B7,
		"Midnight": 0x212730,
		"Midnight Green": 0x465E50,
		"Mist Blue": 0xAEC6DC,
		"Natural": 0x9C978E,
		"Natural Titanium": 0xA6A198,
		"Night Blue": 0x22304A,
		"Night Sky": 0x233044,
		"Orange": 0xF07832,
		"Pacific Blue": 0x2E4E63,
		"Pearl White": 0xF2F0EB,
		"Pink": 0xF4C2CE,
		"Purple": 0xC2B2D6,
		"Radiant Gold": 0xE3C17D,
		"Rose Gold": 0xE4BEB5,
		"Rose Pink": 0xE9B7BF,
		"Sage": 0x96AB96,
		"Sierra Blue": 0x9AB8CE,
		"Silver": 0xD8DADF,
		"Silver Stainless Steel": 0xD2D4D9,
		"Sky Blue": 0xB2CEE2,
		"Slate": 0x5A5E66,
		"Soft Pink": 0xF6D3DA,
		"Space Black": 0x252528,
		"Space Black Stainless Steel": 0x212124,
		"Space Black Titanium": 0x27272A,
		"Space Grey": 0x6E7075,
		"Stainless Steel": 0xC6C8CE,
		"Star White": 0xF5F4F0,
		"Starlight": 0xEFE7D8,
		"Teal": 0x498B8D,
		"Titanium": 0x9E9990,
		"Ultramarine": 0x4B62C2,
		"White": 0xF5F5F7,
		"White & Silver": 0xEAECEF,
		"White Ceramic": 0xF2F2F0,
		"White Titanium": 0xE6E5E0,
		"Yellow": 0xF5D959,
	]

	private static let fallbackKeywords: [(word: String, hex: UInt32)] = [
		("jet black", 0x0B0B0D),
		("space black", 0x252528),
		("midnight", 0x212730),
		("black", 0x1D1D1F),
		("graphite", 0x4E4F54),
		("slate", 0x5A5E66),
		("grey", 0x6E7075),
		("gray", 0x6E7075),
		("starlight", 0xEFE7D8),
		("natural", 0xA6A198),
		("titanium", 0x9E9990),
		("white", 0xF5F5F7),
		("silver", 0xD8DADF),
		("rose", 0xE4BEB5),
		("gold", 0xE4C696),
		("bronze", 0x6B513E),
		("ultramarine", 0x4B62C2),
		("indigo", 0x3E457A),
		("teal", 0x498B8D),
		("blue", 0x3A6EA5),
		("green", 0xA8C8B0),
		("sage", 0x96AB96),
		("purple", 0xC2B2D6),
		("lavender", 0xC9BFE0),
		("pink", 0xF4C2CE),
		("coral", 0xFF6B53),
		("orange", 0xF07832),
		("yellow", 0xF5D959),
		("red", 0xD92B2B),
	]
}

/// One named Apple finish and all the devices that came in it.
nonisolated struct FinishGroup: Identifiable, Hashable, Sendable {
	let id: String
	let name: String
	let aliases: [String]
	/// How it looks on the newest device that comes in it, as one name covers a slightly different colour each year.
	let appearance: FinishAppearance
	let shade: ShadeFamily
	let devices: [Device]
	var swatch: ColourSwatch { ColourSwatch(hex: appearance.colour.hex) }

	/// True when a search matched a device inside this finish rather than the finish name itself.
	var matchesByDevice = false

	func matchesFinish(query: String, prepared: FuzzyTextSearch.PreparedQuery? = nil) -> Bool {
		let stripped = query.hasPrefix("#") ? String(query.dropFirst()) : query
		if !stripped.isEmpty, swatch.hexString.dropFirst().localizedStandardContains(stripped) {
			return true
		}
		if let prepared {
			return prepared.score(fields: aliases) != nil
		}
		return FuzzyTextSearch.matches(aliases, query: query)
	}
}

/// Finishes grouped under a single shade family.
nonisolated struct ShadeSection: Identifiable, Sendable {
	let shade: ShadeFamily
	let finishes: [FinishGroup]

	var id: ShadeFamily { shade }
}

/// Indexes every device finish in the catalogue by shade family and swatch.
nonisolated struct ColourBrowserIndex: Sendable {
	let groups: [FinishGroup]
	let categories: [DeviceCategory]

	init(catalogue: Catalogue) {
		struct Bucket {
			var aliases: Set<String> = []
			var devices: [Device] = []
			var newest: (released: String, finish: Finish)?
			var seenDeviceIDs: Set<String> = []
		}

		var buckets: [String: Bucket] = [:]
		var presentCategories: Set<String> = []

		for device in catalogue.devices {
			guard !device.finishes.isEmpty else { continue }
			presentCategories.insert(device.category)
			for finish in device.finishes {
				let key = ColourSwatch.normaliseName(finish.name)
				var bucket = buckets[key] ?? Bucket()
				bucket.aliases.insert(finish.name)
				let released = device.released ?? ""
				if bucket.newest.map({ released > $0.released }) ?? true { bucket.newest = (released, finish) }
				if bucket.seenDeviceIDs.insert(device.id).inserted {
					bucket.devices.append(device)
				}
				buckets[key] = bucket
			}
		}

		groups = buckets.compactMap { name, bucket in
			guard let newest = bucket.newest else { return nil }
			return FinishGroup(
				id: name,
				name: name,
				aliases: bucket.aliases.sorted(),
				appearance: newest.finish.shownAppearance,
				// The name sorts it into a family, so Midnight stays with the blacks however blue it measures.
				shade: ColourSwatch.swatch(forFinishName: name).shade,
				devices: bucket.devices
			)
		}
		.sorted(by: Self.compareFinishes)

		categories = DeviceCategory.allCases.filter { presentCategories.contains($0.rawValue) }
	}

	/// Shade families that contain at least one finish for the chosen device kinds.
	func availableShades(for categories: Set<DeviceCategory>) -> [ShadeFamily] {
		let matching = groups.filter { group in
			categories.isEmpty || group.devices.contains { device in
				device.deviceCategory.map(categories.contains) ?? false
			}
		}
		let present = Set(matching.map(\.shade))
		return ShadeFamily.allCases.filter(present.contains)
	}

	/// Returns matching shade sections for the active shade pill, device-kind filter and search query.
	func sections(
		shade: ShadeFamily?,
		categories: Set<DeviceCategory>,
		query: String
	) -> [ShadeSection] {
		let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
		let prepared = FuzzyTextSearch.PreparedQuery(trimmed)
		let filtered: [FinishGroup] = groups.compactMap { group in
			if let shade, group.shade != shade { return nil }

			let categoryDevices = categories.isEmpty
				? group.devices
				: group.devices.filter { device in
					device.deviceCategory.map(categories.contains) ?? false
				}
			guard !categoryDevices.isEmpty else { return nil }

			guard let prepared else {
				return FinishGroup(
					id: group.id,
					name: group.name,
					aliases: group.aliases,
					appearance: group.appearance,
					shade: group.shade,
					devices: categoryDevices
				)
			}

			if group.matchesFinish(query: trimmed, prepared: prepared) {
				return FinishGroup(
					id: group.id,
					name: group.name,
					aliases: group.aliases,
					appearance: group.appearance,
					shade: group.shade,
					devices: categoryDevices
				)
			}

			let matchingDevices = categoryDevices.filter { Self.device($0, matches: prepared) }
			guard !matchingDevices.isEmpty else { return nil }
			return FinishGroup(
				id: group.id,
				name: group.name,
				aliases: group.aliases,
				appearance: group.appearance,
				shade: group.shade,
				devices: matchingDevices,
				matchesByDevice: true
			)
		}

		let byShade = Dictionary(grouping: filtered, by: \.shade)
		return ShadeFamily.allCases.compactMap { family in
			guard let finishes = byShade[family], !finishes.isEmpty else { return nil }
			return ShadeSection(shade: family, finishes: finishes)
		}
	}

	private static func device(_ device: Device, matches prepared: FuzzyTextSearch.PreparedQuery) -> Bool {
		var fields = [device.name]
		if let category = device.deviceCategory {
			fields.append(category.familyTitle(device.family))
		}
		if let year = device.year {
			fields.append(String(year))
		}
		return prepared.score(fields: fields) != nil
	}

	/// Sorts neutral shades from lightest to darkest, and chromatic shades around the hue wheel.
	private static func compareFinishes(_ lhs: FinishGroup, _ rhs: FinishGroup) -> Bool {
		if lhs.shade != rhs.shade {
			let leftIndex = ShadeFamily.allCases.firstIndex(of: lhs.shade) ?? 0
			let rightIndex = ShadeFamily.allCases.firstIndex(of: rhs.shade) ?? 0
			return leftIndex < rightIndex
		}
		let leftHSL = lhs.swatch.hsl
		let rightHSL = rhs.swatch.hsl
		if lhs.shade.sortsByLightness {
			if abs(leftHSL.lightness - rightHSL.lightness) > 0.005 {
				return leftHSL.lightness > rightHSL.lightness
			}
			return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
		}
		// Wrap hues >= 300° before 0° so pinks and reds order smoothly across the red boundary.
		let leftHue = lhs.shade == .redAndPink && leftHSL.hue >= 300 ? leftHSL.hue - 360 : leftHSL.hue
		let rightHue = rhs.shade == .redAndPink && rightHSL.hue >= 300 ? rightHSL.hue - 360 : rightHSL.hue
		if abs(leftHue - rightHue) > 2.0 {
			return leftHue < rightHue
		}
		if abs(leftHSL.lightness - rightHSL.lightness) > 0.01 {
			return leftHSL.lightness > rightHSL.lightness
		}
		return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
	}
}
