import CoreGraphics
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

// Share cards are drawn in one go by ImageRenderer, so everything on them has to be ready at once:
// photos come from the asset packs or the photo cache. The share sheet fetches missing ones and draws again.

/// How a share card looks. Picked in the share sheet, apart from the app's own appearance.
enum ShareCardStyle: String, CaseIterable, Identifiable {
	case light
	case dark

	var id: Self { self }

	var title: String {
		switch self {
			case .light: String(localized: "Light")
			case .dark: String(localized: "Dark")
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

enum ShareCardDate {
	/// Such as "September 2017". Only the year when the catalogue doesn't know the month, so nothing is made up.
	static func monthYear(_ released: String?, year knownYear: Int? = nil) -> String? {
		let parts = (released ?? "").split(separator: "-").compactMap { Int($0) }
		guard let year = parts.first ?? knownYear else { return nil }
		var calendar = Calendar(identifier: .gregorian)
		calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
		guard parts.count >= 2, let month = calendar.date(from: DateComponents(year: year, month: parts[1], day: 1)) else {
			return String(year)
		}
		let formatter = DateFormatter()
		formatter.locale = Locale.current
		formatter.timeZone = TimeZone(identifier: "UTC")
		formatter.dateFormat = "LLLL yyyy"
		return formatter.string(from: month)
	}
}

/// A drawn card, ready for the share sheet as a PNG.
nonisolated struct ShareCardImage: Transferable, Sendable {
	let picture: CGImage
	let fileName: String

	static var transferRepresentation: some TransferRepresentation {
		DataRepresentation(exportedContentType: .png) { card in
			try card.png()
		}
		.suggestedFileName { card in
			card.fileName
		}
	}

	/// Encoded only when it's shared, as it takes long enough to stall the sheet.
	private func png() throws -> Data {
		let data = NSMutableData()
		guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else {
			throw CocoaError(.fileWriteUnknown)
		}
		CGImageDestinationAddImage(destination, picture, nil)
		guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
		return data as Data
	}
}

enum ShareCardRenderer {
	/// Draws a card, and returns it as a picture for the preview and ready to share as a PNG.
	static func render(_ card: some View, named name: String) -> (preview: CGImage, image: ShareCardImage)? {
		let renderer = ImageRenderer(content: card)
		renderer.scale = ShareCardLayout.scale
		// Transparent outside rounded corners, so a card's picture keeps them.
		renderer.isOpaque = false
		guard let cgImage = renderer.cgImage else { return nil }
		return (cgImage, ShareCardImage(picture: cgImage, fileName: name))
	}
}
