import SwiftUI

/// A part's photo, or a symbol that stands in until there's one.
struct PartArt: View {
	let part: Part

	var body: some View {
		Group {
			if let asset = part.imageAsset {
				CatalogueImage(asset)
			} else {
				part.type.image
					.resizable()
					.scaledToFit()
					.foregroundStyle(.secondary)
			}
		}
		.accessibilityHidden(true)
	}
}
