import CoreGraphics
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

// Share cards are drawn in one go by ImageRenderer, so everything on them has to be ready at once:
// photos come from the asset packs or the photo cache, never from the network.

/// How a share card looks. Picked in the share sheet, apart from the app's own appearance.
enum ShareCardStyle: String, CaseIterable, Identifiable {
	case light
	case dark

	var id: Self { self }

	var title: String {
		switch self {
			case .light: "Light"
			case .dark: "Dark"
		}
	}

	var colorScheme: ColorScheme {
		switch self {
			case .light: .light
			case .dark: .dark
		}
	}
}

/// The size every card is drawn at. 4:5 suits most places people post photos.
enum ShareCardLayout {
	static let size = CGSize(width: 400, height: 500)
	/// 1200 by 1500 pixels.
	static let scale: CGFloat = 3
}

/// A drawn card, ready for the share sheet as a PNG.
nonisolated struct ShareCardImage: Transferable, Sendable {
	let png: Data
	let fileName: String

	static var transferRepresentation: some TransferRepresentation {
		DataRepresentation(exportedContentType: .png) { card in
			card.png
		}
		.suggestedFileName { card in
			card.fileName
		}
	}
}

enum ShareCardRenderer {
	/// Draws a card, and returns it as a picture for the preview and as PNG data for sharing.
	static func render(_ card: some View, named name: String) -> (preview: CGImage, image: ShareCardImage)? {
		let renderer = ImageRenderer(content: card)
		renderer.scale = ShareCardLayout.scale
		// Transparent outside rounded corners, so a card's picture keeps them.
		renderer.isOpaque = false
		guard let cgImage = renderer.cgImage, let png = pngData(from: cgImage) else { return nil }
		return (cgImage, ShareCardImage(png: png, fileName: name))
	}

	private static func pngData(from image: CGImage) -> Data? {
		let data = NSMutableData()
		guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
		CGImageDestinationAddImage(destination, image, nil)
		guard CGImageDestinationFinalize(destination) else { return nil }
		return data as Data
	}
}
