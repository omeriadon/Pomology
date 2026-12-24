import SwiftUI

/// A band maker's name, drawn in the text colour. It's text because the makers' logos are theirs.
struct MakerLogo: View {
	let maker: BandMaker
	var height: CGFloat = 16

	var body: some View {
		Text(maker.title)
			.font(.system(size: height * 0.8, weight: .semibold))
			.frame(height: height)
	}
}
