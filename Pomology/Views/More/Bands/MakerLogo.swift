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
			} else {
				Image(systemName: "apple.logo")
					.font(.system(size: height))
			}
		}
		.accessibilityLabel(maker.title)
	}
}
