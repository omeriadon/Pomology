import SwiftUI

/// A part's photo, or a symbol that stands in until there's one.
struct PartArt: View {
	let part: Part
	/// Shows this colour's photo, where the part has one for each.
	var finish: Finish?
	var quality = CatalogueImages.Quality.thumbnail

	var body: some View {
		Group {
			if let asset = part.imageAsset(for: finish) {
				CatalogueImage(asset, quality: quality)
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
