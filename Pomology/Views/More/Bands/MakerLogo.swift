import SwiftUI

/// A partner's logo, or Apple's, drawn in the text colour.
struct MakerLogo: View {
	let maker: BandMaker
	var height: CGFloat = 16

	var body: some View {
		Group {
			if let logo = maker.logo {
				Image(logo)
					.resizable()
					.scaledToFit()
					.frame(height: height)
					// Nike's artwork has more space around the swoosh, so it's drawn smaller to look the same height.
					.scaleEffect(maker == .nike ? 0.7 : 1)
			} else {
				// Sized like the partner logos, so every maker's logo is the same height.
				Image(systemName: "apple.logo")
					.resizable()
					.scaledToFit()
					.frame(height: height)
			}
		}
		.accessibilityLabel(maker.title)
	}
}
