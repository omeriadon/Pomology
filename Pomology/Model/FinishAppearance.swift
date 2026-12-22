import Foundation

/// What a finish looks like: its colours, and how its surface treats light. `finishSurface` in FinishSurface.metal draws it.
/// The treatment sets how it handles light, and any of the numbers can be recorded to override it.
nonisolated struct FinishAppearance: Decodable, Hashable, Sendable {
	/// The colour in even light, away from reflections.
	let colour: FinishColour
	/// The colour where light catches it.
	var highlight: FinishColour?
	/// The colour where it falls into shade.
	var shadow: FinishColour?
	let material: FinishMaterial
	let treatment: FinishTreatment

	/// All from 0 to 1.
	/// How much it reflects like bare metal, tinting its reflections with its own colour.
	var metallic: Double?
	/// 0 is a mirror and 1 scatters light completely.
	var roughness: Double?
	/// A clear shine over the colour, as on glass or glazed ceramic.
	var gloss: Double?
	/// How strong the speckle of a blasted or moulded surface is.
	var grain: Double?
	/// How coarse that speckle is.
	var grainSize: Double?
	/// How strong the straight lines of brushed metal are.
	var brushing: Double?
	/// How strong the pattern of a knitted or woven surface is.
	var weave: Double?
	/// How far the colour seems to sit below the surface, as in colour-infused glass.
	var depth: Double?

	/// A body that shows around the face, as on iPhone 17 Pro. Most finishes have none.
	var edge: FinishEdge?
}

nonisolated struct FinishEdge: Decodable, Hashable, Sendable {
	let colour: FinishColour
	var highlight: FinishColour?
	var shadow: FinishColour?
	let material: FinishMaterial
	let treatment: FinishTreatment
}

nonisolated enum FinishMaterial: String, Decodable, Hashable, Sendable {
	case aluminium
	case titanium
	case stainlessSteel = "stainless-steel"
	case ceramic
	case glass
	case plastic
	case fabric
	case other

	/// A material this version of the app doesn't know still has a colour to show.
	init(from decoder: any Decoder) throws {
		self = try Self(rawValue: decoder.singleValueContainer().decode(String.self)) ?? .other
	}
}

nonisolated enum FinishTreatment: String, Decodable, Hashable, Sendable {
	/// Fine-blasted, dyed aluminium with a soft satin sheen.
	case anodised
	/// Bare or coated metal blasted to an even, dull grey sheen.
	case blasted
	/// Metal with straight, visible lines.
	case brushed
	/// Metal polished to a mirror.
	case polished
	/// Smooth glass, glazed ceramic or shiny plastic.
	case glossy
	/// Glass etched to a soft matte.
	case frosted
	/// Plastic or ceramic with no shine.
	case matte
	/// Knitted mesh or woven fabric.
	case woven

	init(from decoder: any Decoder) throws {
		self = try Self(rawValue: decoder.singleValueContainer().decode(String.self)) ?? .matte
	}
}

/// An sRGB colour, written as `#RRGGBB`.
nonisolated struct FinishColour: Decodable, Hashable, Sendable {
	let hex: UInt32

	init(hex: UInt32) { self.hex = hex }

	init(from decoder: any Decoder) throws {
		let container = try decoder.singleValueContainer()
		let text = try container.decode(String.self)
		guard text.count == 7, text.hasPrefix("#"), let hex = UInt32(text.dropFirst(), radix: 16) else {
			throw DecodingError.dataCorruptedError(in: container, debugDescription: "\(text) isn't a colour like #A1B2C3")
		}
		self.hex = hex
	}

	/// Red, green and blue from 0 to 1.
	var components: [Double] {
		[16, 8, 0].map { Double((hex >> UInt32($0)) & 0xFF) / 255 }
	}

	/// How bright it looks, from 0 to 1.
	var luminance: Double {
		let linear = components.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
		return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
	}

	func mixed(with other: FinishColour, by amount: Double) -> FinishColour {
		let mixed = zip(components, other.components).map { UInt32((($0 + ($1 - $0) * amount) * 255).rounded()) }
		return FinishColour(hex: mixed[0] << 16 | mixed[1] << 8 | mixed[2])
	}

	static let white = FinishColour(hex: 0xFFFFFF)
	static let black = FinishColour(hex: 0x000000)
}

// MARK: Shader values

nonisolated extension FinishTreatment {
	struct Light {
		var metallic = 0.0
		var roughness = 0.5
		var gloss = 0.0
		var grain = 0.0
		var grainSize = 0.3
		var brushing = 0.0
		var weave = 0.0
		var depth = 0.0
	}

	/// How each treatment handles light before anything recorded for a finish overrides it.
	var light: Light {
		switch self {
			case .anodised: Light(metallic: 0.7, roughness: 0.55, grain: 0.3, grainSize: 0.2)
			case .blasted: Light(metallic: 0.8, roughness: 0.7, grain: 0.5, grainSize: 0.35)
			case .brushed: Light(metallic: 0.9, roughness: 0.35, brushing: 0.8)
			case .polished: Light(metallic: 1, roughness: 0.22)
			case .glossy: Light(roughness: 0.1, gloss: 0.9, depth: 0.3)
			case .frosted: Light(metallic: 0.15, roughness: 0.75, gloss: 0.12, grain: 0.1, grainSize: 0.1, depth: 0.45)
			case .matte: Light(roughness: 0.9, grain: 0.12)
			case .woven: Light(roughness: 1, weave: 0.7)
		}
	}
}

nonisolated extension FinishAppearance {
	/// The values the shader takes: whether there's an edge, then `readSurface`'s values for the face and the edge.
	var shaderValues: [Float] {
		var light = treatment.light
		light.metallic = metallic ?? light.metallic
		light.roughness = roughness ?? light.roughness
		light.gloss = gloss ?? light.gloss
		light.grain = grain ?? light.grain
		light.grainSize = grainSize ?? light.grainSize
		light.brushing = brushing ?? light.brushing
		light.weave = weave ?? light.weave
		light.depth = depth ?? light.depth
		let face = Self.values(colour, highlight, shadow, light)
		guard let edge else { return [0] + face + face }
		return [1] + face + Self.values(edge.colour, edge.highlight, edge.shadow, edge.treatment.light)
	}

	/// One surface's values, in the order `readSurface` takes them in FinishSurface.metal.
	private static func values(_ colour: FinishColour, _ highlight: FinishColour?, _ shadow: FinishColour?, _ light: FinishTreatment.Light) -> [Float] {
		let lit = highlight ?? colour.mixed(with: .white, by: 0.25 + 0.3 * light.metallic)
		let shaded = shadow ?? colour.mixed(with: .black, by: 0.25 + 0.2 * light.metallic)
		let numbers = [light.metallic, light.roughness, light.gloss, light.grain, light.grainSize, light.brushing, light.weave, light.depth]
		return (colour.components + lit.components + shaded.components + numbers).map(Float.init)
	}

	/// Whether text over it reads best in white.
	var prefersLightText: Bool { colour.luminance < 0.28 }
}
