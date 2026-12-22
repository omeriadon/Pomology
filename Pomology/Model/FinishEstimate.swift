import Foundation

nonisolated extension Finish {
	/// The recorded appearance, or one worked out from the finish's name and materials until it's been recorded.
	var shownAppearance: FinishAppearance { appearance ?? estimatedAppearance }

	private var estimatedAppearance: FinishAppearance {
		let colour = FinishColour(hex: ColourSwatch.swatch(forFinishName: name).hex)
		// A Pro iPhone's brushed titanium is what it's known for, more than its glass.
		if frame == "Titanium", let back, back.localizedStandardContains("glass") {
			return FinishAppearance(colour: colour, material: .titanium, treatment: .brushed)
		}
		// An Apple Watch's back is only its sensor cover, so the case carries the colour.
		let isSensorCover = back.map { $0 == "Ceramic" || $0.localizedStandardContains("composite") } ?? false
		return Self.surface(isSensorCover ? frame : back ?? frame, colour: colour)
	}

	private static func surface(_ material: String?, colour: FinishColour) -> FinishAppearance {
		let name = material?.lowercased() ?? ""
		let (material, treatment): (FinishMaterial, FinishTreatment) = if name.contains("matte glass") {
			(.glass, .frosted)
		} else if name.contains("glass") || name.contains("shield") {
			(.glass, .glossy)
		} else if name.contains("alumin") {
			(.aluminium, .anodised)
		} else if name.contains("titanium") {
			(.titanium, .blasted)
		} else if name.contains("steel") {
			(.stainlessSteel, .polished)
		} else if name.contains("ceramic") {
			(.ceramic, .glossy)
		} else {
			(.plastic, .glossy)
		}
		return FinishAppearance(colour: colour, material: material, treatment: treatment)
	}
}
