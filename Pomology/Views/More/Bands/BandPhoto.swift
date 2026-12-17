import PomologyAssets
import SwiftUI

/// One square photo, on white as the chart shows it.
struct BandPhoto: View {
	let asset: String?

	var body: some View {
		Group {
			if let asset {
				Image(asset, bundle: PomologyAssets.bundle(for: asset))
					.resizable()
					.scaledToFit()
			} else {
				Part.Kind.band.image
					.resizable()
					.scaledToFit()
					.foregroundStyle(.gray.opacity(0.4))
					.padding(8)
			}
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.background(.white)
		.clipShape(.rect(cornerRadius: 8, style: .continuous))
		.accessibilityHidden(true)
	}
}
