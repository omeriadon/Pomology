import SwiftUI

/// A chip drawn from its name alone, after Apple's chip badges: a square tile with the logo and name on one
/// line and the tier under it. Snapdragon chips are landscape in red and gold, and Intel chips are blue.
struct ChipArtwork: View {
	let name: String
	var height: CGFloat = 72

	init(name: String, height: CGFloat = 72) {
		self.name = name
		self.height = height
	}

	/// Fits the tile inside a square of the given side length, scaling wider tiles down so none overflow.
	init(name: String, fitting size: CGFloat) {
		self.name = name
		height = size / ChipName(name).aspectRatio
	}

	var body: some View {
		ChipTile(chip: ChipName(name), height: height)
			.accessibilityHidden(true)
	}
}

/// A chip small enough to sit in a line of text or a link: its shape and colours, with just the name and tier on it.
struct ChipBadge: View {
	let name: String
	@ScaledMetric private var scaledSize: CGFloat
	private var fixedSize: CGFloat?

	/// Grows with the text beside it.
	init(name: String, size: CGFloat = 32) {
		self.name = name
		_scaledSize = ScaledMetric(wrappedValue: size, relativeTo: .body)
	}

	/// Always this size, for a list that sets its own artwork size.
	init(name: String, fitting size: CGFloat) {
		self.init(name: name, size: size)
		fixedSize = size
	}

	var body: some View {
		let chip = ChipName(name)
		let size = fixedSize ?? scaledSize
		ChipTile(chip: chip, height: size / chip.aspectRatio, isBadge: true)
			// Every badge takes the same square, so they line up in a list.
			.frame(width: size, height: size)
			.accessibilityHidden(true)
	}
}

/// The parts of a chip name that the tile uses: the mark, the tier and the finish.
nonisolated struct ChipName: Hashable, Sendable {
	enum Style: Hashable, Sendable {
		case apple, snapdragon, intel
		/// Another company's part, which gets no logo.
		case other
	}

	/// The tier printed under the name, if the name has one.
	enum Tier: String, Hashable, Sendable {
		case pro = "Pro"
		case max = "Max"
		case ultra = "Ultra"
	}

	let style: Style
	/// The big text on the tile, such as `A18`, `M5` or `X80`.
	let title: String
	/// The small text under the name, such as `Pro`, `Bionic` or `Snapdragon`.
	let caption: String?
	let tier: Tier?
	/// The number in the name, which picks the finish.
	let number: Int

	init(_ name: String) {
		let words = name.split(separator: " ").map(String.init)
		let lower = name.lowercased()

		if lower.contains("snapdragon") {
			let mark = words.first { word in
				word.uppercased().hasPrefix("X") && word.dropFirst().allSatisfy(\.isNumber)
			} ?? words.last ?? name
			style = .snapdragon
			title = mark.uppercased()
			caption = "Snapdragon"
			tier = nil
			number = Int(mark.dropFirst()) ?? 0
			return
		}

		if lower.contains("intel") {
			let generations = Self.generations(in: name)
			style = .intel
			tier = nil
			number = generations.first ?? 0
			if let xmm = words.firstIndex(of: "XMM"), xmm + 1 < words.count {
				title = words[xmm + 1]
				caption = "Intel XMM"
			} else {
				title = lower.contains("xeon") ? "Xeon" : "Core"
				caption = Self.intelCaption(for: generations)
			}
			return
		}

		let vendor = words.first ?? name
		if ["Infineon", "Qualcomm", "Samsung", "PortalPlayer", "SigmaTel", "Pentium"].contains(vendor), words.count > 1 {
			style = .other
			// `PMB 8878` is one part number with a space in it.
			title = words[1] == "PMB" && words.count > 2 ? words[1] + words[2] : words[1]
			caption = vendor
			tier = nil
			number = 0
			return
		}

		style = .apple
		if lower.hasPrefix("ultra wideband") {
			title = "UWB"
			tier = nil
			let generation = Self.generations(in: name).first
			caption = generation.map { "\($0)\(Self.ordinal(for: $0)) Gen" }
			number = 0
			return
		}
		// `Apple 337S3300` is a part number, under the logo.
		let mark = vendor == "Apple" && words.count > 1 ? words[1] : vendor
		title = mark
		let extras = words.drop { $0 != mark }.dropFirst().filter { !$0.hasPrefix("(") }
		let tier = extras.compactMap { word in Tier(rawValue: word.capitalized) }.first
		self.tier = tier
		caption = tier?.rawValue ?? extras.first
		number = Int(mark.drop { !$0.isNumber }.prefix { $0.isNumber }) ?? 0
	}

	/// The Intel generations a name gives, such as 8 and 9 in `Intel Core (8th and 9th gen)`.
	/// Years and model numbers, such as the 2019 in `Intel Xeon W (2019)`, aren't generations.
	private static func generations(in name: String) -> [Int] {
		let words = name.split { character in
			!character.isLetter && !character.isNumber
		}
		return words.compactMap { word in
			let digits = word.prefix { $0.isNumber }
			let suffix = word.dropFirst(digits.count).lowercased()
			guard !digits.isEmpty, ["st", "nd", "rd", "th"].contains(suffix) else { return nil }
			return Int(digits)
		}
	}

	/// The small text under an Intel chip, such as `Intel · 8th Gen` or `Intel · 8th & 9th Gen`.
	private static func intelCaption(for generations: [Int]) -> String {
		guard !generations.isEmpty else { return "Intel" }
		let names = generations.map { generation in
			"\(generation)\(ordinal(for: generation))"
		}
		return "Intel · \(names.joined(separator: " & ")) Gen"
	}

	private static func ordinal(for number: Int) -> String {
		switch number % 100 {
			case 11, 12, 13: "th"
			default:
				switch number % 10 {
					case 1: "st"
					case 2: "nd"
					case 3: "rd"
					default: "th"
				}
		}
	}

	/// The family letter, such as the `A` in `A18`.
	var family: String {
		String(title.prefix { $0.isLetter })
	}

	/// The tile's width divided by its height. Every Apple chip is square.
	var aspectRatio: CGFloat {
		switch style {
			case .snapdragon: 1.45
			case .intel: 1.15
			case .apple, .other: 1
		}
	}
}
