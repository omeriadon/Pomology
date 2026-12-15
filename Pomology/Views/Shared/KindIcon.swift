import SwiftUI

extension Part.Kind {
	/// Apple's Watch band picture, from the asset catalogue. Bands are the only kind with one.
	static let bandPicture = "Bands/Icons/applewatch-band"

	/// The kind's picture, to size as the caller likes. Every kind except bands uses its SF Symbol.
	@MainActor
	var image: Image {
		self == .band ? Image(Self.bandPicture) : Image(systemName: symbol)
	}

	/// The kind's picture for a label.
	@MainActor
	@ViewBuilder
	var icon: some View {
		if self == .band {
			image
				.resizable()
				.scaledToFit()
				.frame(width: 22, height: 22)
		} else {
			image
		}
	}
}
