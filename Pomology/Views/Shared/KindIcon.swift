import SwiftUI

extension Part.Kind {
	/// Apple's Watch band picture, from the asset catalogue. Bands are the only kind with one.
	static let bandPicture = "Bands/Icons/applewatch-band"

	/// The kind's picture, to size as the caller likes. Bands use a picture, legacy machines our own symbol, and every
	/// other kind its SF Symbol.
	@MainActor
	var image: Image {
		switch self {
			case .band: Image(Self.bandPicture)
			case .legacy: Image(symbol)
			default: Image(systemName: symbol)
		}
	}

	/// The kind's picture for a menu. Menus ignore frames, so the band picture is redrawn at the size of a symbol.
	@MainActor
	var menuImage: Image {
		guard self == .band else { return image }
		let side: CGFloat = 18
		return Image(size: CGSize(width: side, height: side)) { context in
			let picture = context.resolve(Image(Self.bandPicture))
			let scale = side / max(picture.size.width, picture.size.height)
			let size = CGSize(width: picture.size.width * scale, height: picture.size.height * scale)
			context.draw(picture, in: CGRect(x: (side - size.width) / 2, y: (side - size.height) / 2, width: size.width, height: size.height))
		}
		.renderingMode(.template)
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
