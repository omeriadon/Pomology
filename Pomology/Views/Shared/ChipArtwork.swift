import SwiftUI

/// A chip drawn from its name alone, like a chip tile: a dark tile lit from one corner, a faint die
/// drawing behind the name, and the name with its tier under it. Apple chips are square, except the
/// upgraded M-series chips, which are wider. Snapdragon chips are landscape and use Qualcomm's red
/// and gold. Intel chips are blue with square corners.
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
		height = size / max(1, ChipName(name).aspectRatio)
	}

	private var chip: ChipName { ChipName(name) }

	var body: some View {
		Group {
			switch chip.style {
				case .apple: AppleChipTile(chip: chip, height: height)
				case .snapdragon: SnapdragonChipTile(chip: chip, height: height)
				case .intel: IntelChipTile(chip: chip, height: height)
			}
		}
		.accessibilityHidden(true)
	}
}

/// The parts of a chip name that the tile uses: the mark, the tier and the colour.
nonisolated struct ChipName: Hashable, Sendable {
	enum Style: Hashable, Sendable {
		case apple, snapdragon, intel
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
	/// The tier in the name. Only the M-series chips are wider for it.
	let tier: Tier?
	/// The number in the name. It only picks the colours.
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
			let digits = String(name.filter(\.isNumber))
			style = .intel
			title = "Core"
			tier = nil
			number = Int(digits) ?? 0
			caption = digits.isEmpty ? "Intel" : "Intel · \(digits)\(Self.ordinal(for: number)) Gen"
			return
		}

		style = .apple
		let mark = words.first ?? name
		title = mark
		let extras = words.dropFirst().filter { !$0.hasPrefix("(") }
		let tier = extras.compactMap { word in Tier(rawValue: word.capitalized) }.first
		self.tier = tier
		caption = tier?.rawValue ?? extras.first
		number = Int(mark.filter(\.isNumber)) ?? 0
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

	/// The family letter, such as the `A` in `A18`. A name with no letter is Apple silicon too.
	var family: String {
		String(title.prefix { $0.isLetter })
	}

	/// Only the M-series chips have a wider tile for a higher tier.
	var isUpgraded: Bool {
		family == "M" && tier != nil
	}

	/// The tile's width divided by its height.
	var aspectRatio: CGFloat {
		if style == .snapdragon { return 1.6 }
		if style == .intel { return 1.15 }
		guard isUpgraded else { return 1 }
		switch tier {
			case .ultra: return 1.85
			case .max: return 1.5
			default: return 1.3
		}
	}
}

/// The colours of a chip's tile, taken from the chip posters.
nonisolated struct ChipPalette: Sendable {
	let corner: Color
	let mid: Color
	let deep: Color
	let shadow: Color
	let rim: Color
	let ink: Color
	/// A plain graphite tile, with no corner glow.
	var matte = false

	init(corner: UInt32, mid: UInt32, deep: UInt32, shadow: UInt32, rim: UInt32, ink: UInt32, matte: Bool = false) {
		self.corner = Color(hex: corner)
		self.mid = Color(hex: mid)
		self.deep = Color(hex: deep)
		self.shadow = Color(hex: shadow)
		self.rim = Color(hex: rim)
		self.ink = Color(hex: ink)
		self.matte = matte
	}
}

private extension ChipPalette {
	/// The A- and M-series chips with no tier.
	static let silicon = ChipPalette(
		corner: 0xBDF0E0, mid: 0x46CDAF, deep: 0x2074A0,
		shadow: 0x13303D, rim: 0xC3E3E2, ink: 0xD3E2DF
	)
	static let pro = ChipPalette(
		corner: 0xA8D8F0, mid: 0x4594E1, deep: 0x153ECA,
		shadow: 0x1A2358, rim: 0xB5CDF0, ink: 0xC6DCEB
	)
	static let max = ChipPalette(
		corner: 0xDCB4E2, mid: 0xA364D7, deep: 0x5C25B4,
		shadow: 0x2C0656, rim: 0xC8B8E2, ink: 0xDDD0EA
	)
	static let ultra = ChipPalette(
		corner: 0xF6B48E, mid: 0xC97FB6, deep: 0x3C44B1,
		shadow: 0x0B1636, rim: 0xAAB8E0, ink: 0xE7D9EE
	)
	/// The Watch, audio, modem and wireless chips, which have no tier.
	static let graphite = ChipPalette(
		corner: 0x8A8A92, mid: 0x4A4A52, deep: 0x2A2A2E,
		shadow: 0x101012, rim: 0x9A9AA2, ink: 0xF5F5F7, matte: true
	)
	static let snapdragon = ChipPalette(
		corner: 0xFF6A52, mid: 0xE71324, deep: 0x7A0B12,
		shadow: 0x2A0A0D, rim: 0xD8A94A, ink: 0xF7F3EE
	)
	static let intel = ChipPalette(
		corner: 0x9BD5F5, mid: 0x3D8FD4, deep: 0x0E3D6B,
		shadow: 0x081A2B, rim: 0xA7C4D8, ink: 0xE6F1F8
	)
}

private extension ChipName {
	var palette: ChipPalette {
		switch style {
			case .snapdragon: .snapdragon
			case .intel: .intel
			case .apple:
				switch tier {
					case .pro: .pro
					case .max: .max
					case .ultra: .ultra
					case nil: (family == "A" || family == "M") ? .silicon : .graphite
				}
		}
	}
}

// MARK: - Apple

/// Apple's silicon: a square tile, or a wide one for a Pro, Max or Ultra M-series chip.
private struct AppleChipTile: View {
	let chip: ChipName
	let height: CGFloat

	private var width: CGFloat { height * chip.aspectRatio }

	var body: some View {
		ChipTile(palette: chip.palette, width: width, height: height) {
			ChipLabel(
				title: chip.title,
				caption: height >= 56 ? chip.caption : nil,
				palette: chip.palette,
				width: width,
				height: height,
				showsLogo: height >= 52 && chip.title.count <= 5
			)
		}
	}
}

// MARK: - Snapdragon

/// Qualcomm's modems: landscape, chamfered, in red and gold, with the Snapdragon name under the mark.
private struct SnapdragonChipTile: View {
	let chip: ChipName
	let height: CGFloat

	private var width: CGFloat { height * chip.aspectRatio }

	var body: some View {
		ChipTile(palette: chip.palette, width: width, height: height, cut: height * 0.24) {
			ChipLabel(
				title: chip.title,
				caption: height >= 56 ? chip.caption : nil,
				palette: chip.palette,
				width: width,
				height: height,
				showsLogo: false
			)
		}
	}
}

// MARK: - Intel

/// Intel's Core: blue, with almost square corners, so it never reads as Apple silicon.
private struct IntelChipTile: View {
	let chip: ChipName
	let height: CGFloat

	private var width: CGFloat { height * chip.aspectRatio }

	var body: some View {
		ChipTile(palette: chip.palette, width: width, height: height) {
			ChipLabel(
				title: chip.title,
				caption: height >= 56 ? chip.caption : nil,
				palette: chip.palette,
				width: width,
				height: height,
				showsLogo: false
			)
		}
	}
}

// MARK: - Tile

/// The tile itself: base colour, corner glow, a faint die drawing and the label.
private struct ChipTile<Content: View>: View {
	let palette: ChipPalette
	let width: CGFloat
	let height: CGFloat
	/// The corner cut off the package. Zero gives Apple's rounded corners.
	var cut: CGFloat = 0
	let content: Content

	init(palette: ChipPalette, width: CGFloat, height: CGFloat, cut: CGFloat = 0, @ViewBuilder content: () -> Content) {
		self.palette = palette
		self.width = width
		self.height = height
		self.cut = cut
		self.content = content()
	}

	private var side: CGFloat { min(width, height) }
	private var shape: ChipTileShape {
		ChipTileShape(radius: side * (cut > 0 ? 0.05 : 0.07), cut: cut)
	}

	var body: some View {
		ZStack {
			base
			if !palette.matte {
				glow
			}
			if height >= 44 {
				DieFloorplan()
					.stroke(palette.ink.opacity(0.22), lineWidth: max(0.5, side * 0.006))
					.padding(side * 0.06)
					.mask(
						RadialGradient(
							stops: [
								.init(color: .clear, location: 0.5),
								.init(color: .black, location: 1),
							],
							center: .center,
							startRadius: 0,
							endRadius: side * 0.62
						)
					)
			}
			content
				.padding(.horizontal, width * 0.06)
		}
		.frame(width: width, height: height)
		.overlay {
			shape.stroke(rim, lineWidth: max(1, side * 0.016))
		}
		.clipShape(shape)
		.shadow(color: .black.opacity(0.18), radius: height * 0.06, y: height * 0.02)
	}

	@ViewBuilder private var base: some View {
		if palette.matte {
			LinearGradient(
				colors: [Color(hex: 0x36353B), Color(hex: 0x1B1B1E), Color(hex: 0x0B0B0D)],
				startPoint: .topLeading,
				endPoint: .bottomTrailing
			)
		} else {
			LinearGradient(
				colors: [palette.shadow, Color(hex: 0x060609)],
				startPoint: .topTrailing,
				endPoint: .bottomLeading
			)
		}
	}

	/// The light from the bottom-left corner, in the chip's colours.
	private var glow: some View {
		let radius = (width * width + height * height).squareRoot() * 0.62
		return ZStack {
			RadialGradient(
				stops: [
					.init(color: palette.corner.opacity(0.9), location: 0),
					.init(color: palette.mid.opacity(0.85), location: 0.18),
					.init(color: palette.deep.opacity(0.7), location: 0.4),
					.init(color: .clear, location: 0.72),
				],
				center: .bottomLeading,
				startRadius: 0,
				endRadius: radius
			)
		}
	}

	private var rim: LinearGradient {
		if palette.matte {
			LinearGradient(
				stops: [
					.init(color: .white.opacity(0.3), location: 0),
					.init(color: .white.opacity(0.06), location: 0.5),
					.init(color: .white.opacity(0.14), location: 1),
				],
				startPoint: .topLeading,
				endPoint: .bottomTrailing
			)
		} else {
			LinearGradient(
				stops: [
					.init(color: palette.corner, location: 0),
					.init(color: palette.rim, location: 0.3),
					.init(color: palette.rim.opacity(0.45), location: 0.62),
					.init(color: palette.rim, location: 1),
				],
				startPoint: .bottomLeading,
				endPoint: .topTrailing
			)
		}
	}
}

/// The name, with the Apple logo before it and the tier under it.
private struct ChipLabel: View {
	let title: String
	let caption: String?
	let palette: ChipPalette
	let width: CGFloat
	let height: CGFloat
	let showsLogo: Bool

	private var compact: Bool { height < 56 }

	private var nameSize: CGFloat {
		compact ? min(height * 0.42, width * 0.36) : min(height * 0.32, width * 0.28)
	}

	private var captionSize: CGFloat {
		min(min(width, height) * (compact ? 0.13 : 0.11), nameSize * 0.42)
	}

	var body: some View {
		VStack(spacing: caption == nil ? 0 : captionSize * 0.3) {
			HStack(spacing: nameSize * 0.16) {
				if showsLogo {
					Image(systemName: "apple.logo")
						.font(.system(size: nameSize * 0.78, weight: .medium))
						.baselineOffset(nameSize * 0.04)
				}
				Text(title)
					.font(.system(size: nameSize, weight: .semibold))
					.tracking(nameSize * -0.02)
			}
			if let caption {
				Text(caption.uppercased())
					.font(.system(size: captionSize, weight: .semibold))
					.tracking(captionSize * 0.06)
					.opacity(0.85)
			}
		}
		.foregroundStyle(palette.ink)
		.lineLimit(1)
		.minimumScaleFactor(0.6)
	}
}

// MARK: - Shapes

/// A tile with rounded corners, or with one corner cut off for a Snapdragon package.
private struct ChipTileShape: Shape {
	let radius: CGFloat
	var cut: CGFloat = 0

	func path(in rect: CGRect) -> Path {
		guard cut > 0 else {
			return Path(roundedRect: rect, cornerRadius: radius, style: .continuous)
		}
		var path = Path()
		path.move(to: CGPoint(x: rect.minX + radius, y: rect.minY))
		path.addLine(to: CGPoint(x: rect.maxX - cut, y: rect.minY))
		path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + cut))
		path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
		path.addQuadCurve(
			to: CGPoint(x: rect.maxX - radius, y: rect.maxY),
			control: CGPoint(x: rect.maxX, y: rect.maxY)
		)
		path.addLine(to: CGPoint(x: rect.minX + radius, y: rect.maxY))
		path.addQuadCurve(
			to: CGPoint(x: rect.minX, y: rect.maxY - radius),
			control: CGPoint(x: rect.minX, y: rect.maxY)
		)
		path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
		path.addQuadCurve(
			to: CGPoint(x: rect.minX + radius, y: rect.minY),
			control: CGPoint(x: rect.minX, y: rect.minY)
		)
		path.closeSubpath()
		return path
	}
}

/// The blocks of a die, drawn faintly behind the name.
private struct DieFloorplan: Shape {
	private static let blocks: [(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat)] = [
		(0.06, 0.06, 0.32, 0.18), (0.42, 0.06, 0.18, 0.18), (0.64, 0.06, 0.30, 0.18),
		(0.06, 0.28, 0.18, 0.22), (0.28, 0.28, 0.32, 0.22), (0.64, 0.28, 0.30, 0.22),
		(0.06, 0.54, 0.46, 0.16), (0.56, 0.54, 0.18, 0.16), (0.78, 0.54, 0.16, 0.16),
		(0.06, 0.74, 0.18, 0.20), (0.28, 0.74, 0.32, 0.20), (0.64, 0.74, 0.30, 0.20),
	]

	func path(in rect: CGRect) -> Path {
		var path = Path()
		let corner = min(rect.width, rect.height) * 0.02
		for block in Self.blocks {
			let frame = CGRect(
				x: rect.minX + block.x * rect.width,
				y: rect.minY + block.y * rect.height,
				width: block.width * rect.width,
				height: block.height * rect.height
			)
			path.addRoundedRect(in: frame, cornerSize: CGSize(width: corner, height: corner))
		}
		return path
	}
}

private extension Color {
	nonisolated init(hex: UInt32) {
		self.init(
			.sRGB,
			red: Double((hex >> 16) & 0xFF) / 255,
			green: Double((hex >> 8) & 0xFF) / 255,
			blue: Double(hex & 0xFF) / 255
		)
	}
}
