import SwiftUI

/// One square photo, on white as the chart shows it.
struct BandPhoto: View {
	let asset: String?
	/// Shown when there's no photo, if its appearance has been recorded. One guessed from the name could be wrong.
	var colour: Finish?

	var body: some View {
		Group {
			if let asset {
				CatalogueImage(asset)
			} else if let appearance = colour?.appearance {
				FinishFill(appearance: appearance)
					.aspectRatio(1, contentMode: .fit)
					.padding(8)
			} else {
				Part.Kind.band.image
					.resizable()
					.scaledToFit()
					.foregroundStyle(.secondary)
					.padding(8)
			}
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.background(asset == nil ? AnyShapeStyle(.primary.opacity(0.06)) : AnyShapeStyle(.white))
		.clipShape(.rect(cornerRadius: 8, style: .continuous))
		.accessibilityHidden(true)
	}
}
