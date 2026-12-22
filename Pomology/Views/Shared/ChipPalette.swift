import SwiftUI

/// How a chip's tile is coloured, taken from Apple's chip badges.
nonisolated struct ChipPalette: Sendable {
	/// The face, from the top left to the bottom right.
	var face: [Color]
	/// A curved glow from the bottom left corner: colours at 3, 13, 18, 24 and 32% along the diagonal.
	var glow: [Color] = []
	/// The bevel, from the bottom left to the top right.
	var rim: [Color]
	/// The name, from top to bottom.
	var ink: [Color]
	/// The tier, from left to right.
	var tierInk: [Color]
	/// A coloured light around the inside of the edge.
	var halo: [Color] = []
}

extension ChipPalette {
	private nonisolated static func dark(glow: [UInt32], accent: UInt32, ink: UInt32) -> ChipPalette {
		let colours = glow.map { Color(chipHex: $0) }
		return ChipPalette(
			face: [Color(chipHex: 0x0D0B13), Color(chipHex: 0x0D0B13)],
			glow: colours,
			rim: [colours[0], colours[1].opacity(0.75), Color(chipHex: accent).opacity(0.45), Color(chipHex: accent)],
			ink: [Color(chipHex: ink), Color(chipHex: ink)],
			tierInk: [Color(chipHex: ink), Color(chipHex: ink)]
		)
	}

	private nonisolated static func graphite(tier: [UInt32]) -> ChipPalette {
		ChipPalette(
			face: [0x3D3C43, 0x2D2C32, 0x1B1A21, 0x09090D].map { Color(chipHex: $0) },
			rim: [Color(chipHex: 0x6A6972), Color(chipHex: 0x3B3A42), Color(chipHex: 0x2A2930), Color(chipHex: 0x77767F)],
			ink: [Color(chipHex: 0xBFC2D0), Color(chipHex: 0xFFFEFF)],
			tierInk: tier.map { Color(chipHex: $0) }
		)
	}

	private nonisolated static func silver(_ face: [UInt32], rim: [UInt32] = [0xFFFFFF, 0xD5D6DA, 0x9B9CA2, 0xE9E9EC]) -> ChipPalette {
		ChipPalette(
			face: face.map { Color(chipHex: $0) },
			rim: rim.map { Color(chipHex: $0) },
			ink: [Color(chipHex: 0x101010), Color(chipHex: 0x101010)],
			tierInk: [Color(chipHex: 0x101010), Color(chipHex: 0x101010)]
		)
	}

	nonisolated init(_ chip: ChipName) {
		switch chip.style {
			case .snapdragon:
				self.init(
					face: [Color(chipHex: 0xD81B2A), Color(chipHex: 0x8E0D18), Color(chipHex: 0x3A0509)],
					rim: [Color(chipHex: 0xF4D58A), Color(chipHex: 0xB8893A), Color(chipHex: 0x8A6428), Color(chipHex: 0xE7C069)],
					ink: [Color(chipHex: 0xFFFFFF), Color(chipHex: 0xF4ECE4)],
					tierInk: [Color(chipHex: 0xF0D08A), Color(chipHex: 0xF0D08A)]
				)
			case .intel:
				self.init(
					face: [Color(chipHex: 0x2F7FC4), Color(chipHex: 0x14528C), Color(chipHex: 0x092440)],
					rim: [Color(chipHex: 0xBFE4FA), Color(chipHex: 0x5B9BCB), Color(chipHex: 0x2D628F), Color(chipHex: 0x9BD0F0)],
					ink: [Color(chipHex: 0xFFFFFF), Color(chipHex: 0xE4F1FA)],
					tierInk: [Color(chipHex: 0xBFE0F5), Color(chipHex: 0xBFE0F5)]
				)
			case .other:
				self = .graphite(tier: [0xA9ABB6, 0xA9ABB6])
			case .apple:
				self = Self.apple(chip)
		}
	}

	private nonisolated static func apple(_ chip: ChipName) -> ChipPalette {
		switch (chip.family, chip.tier) {
			case ("M", _) where chip.number >= 3:
				switch chip.tier {
					case .pro: return dark(glow: [0xA8D6E7, 0x4FA7E0, 0x2A81DE, 0x0750CF, 0x021D8B], accent: 0x154DB0, ink: 0xC3E0EE)
					case .max: return dark(glow: [0xD9BCDC, 0xAF7ED5, 0x9857D9, 0x6733BF, 0x28196A], accent: 0x5E27BD, ink: 0xE1D9F0)
					case .ultra: return dark(glow: [0xE9CCC1, 0xC08DC5, 0x8574C9, 0x4355B6, 0x1B2462], accent: 0x1B77AE, ink: 0xEEDCEB)
					case nil:
						return chip.number >= 6
							? dark(glow: [0xBEEADF, 0x59D3B7, 0x19B4AB, 0x007DA4, 0x10486B], accent: 0x25758F, ink: 0xCCDBDD)
							: dark(glow: [0xCEF6ED, 0x82DBD0, 0x5FBFC3, 0x3292B2, 0x075380], accent: 0x3194AF, ink: 0xCCDBDD)
				}
			case ("M", .pro): return graphite(tier: [0xCCF0FD, 0x50CFFF])
			case ("M", .max): return graphite(tier: [0xB276FF, 0xB276FF])
			case ("M", .ultra): return graphite(tier: [0xFCF0F0, 0xF2DAD9, 0xA4BFF0, 0xB2DCFE])
			case ("M", nil):
				var palette = graphite(tier: [0xBFC2D0, 0xBFC2D0])
				if chip.number == 1 {
					palette.halo = [0xFF9A5A, 0xFF3D7F, 0x8A4DFF, 0x2FA8FF, 0xFF9A5A].map { Color(chipHex: $0) }
				}
				return palette
			case ("A", _) where chip.number >= 20:
				return silver([0xF7F7F7, 0xF1F1F1, 0xB8B8B8], rim: [0xFFC7B4, 0xF4E3C4, 0xD7DCEC, 0x93ACF5])
			case ("A", .pro) where chip.number >= 19:
				return silver([0xEFEFEF, 0xB4B4B6, 0x616161], rim: [0xD8D8DA, 0x8A8A8D, 0x747477, 0xF4F4F5])
			case ("A", _) where chip.number >= 14:
				return silver([0xF4F4F5, 0xD9DADD, 0xAEB0B5])
			default:
				// Older A chips, and the Watch, audio and wireless chips.
				return graphite(tier: [0xBFC2D0, 0xE6E7EE])
		}
	}
}

extension Color {
	nonisolated init(chipHex hex: UInt32) {
		self.init(
			.sRGB,
			red: Double((hex >> 16) & 0xFF) / 255,
			green: Double((hex >> 8) & 0xFF) / 255,
			blue: Double(hex & 0xFF) / 255
		)
	}
}
