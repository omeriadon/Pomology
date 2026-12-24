import SwiftUI

/// A chip, accessory or legacy machine: its picture, name, kind and when it went on sale.
struct PartShareCard: View {
	let part: Part

	var body: some View {
		ShowcaseShareCard(title: part.name) {
			if Part.Kind.chipKinds.contains(part.type) {
				ChipArtwork(name: part.name, height: 150)
			} else {
				ShareCardPicture(artwork: Self.artwork(for: part), fallback: part.type.image)
					.padding(20)
			}
		} lines: {
			Text(part.type.singularTitle)
			if let released = ShareCardDate.monthYear(part.released) {
				Text(released)
			}
		}
	}

	/// Chips are drawn from their names, so they have no picture to fetch.
	static func artwork(for part: Part) -> ShareCardArtwork? {
		Part.Kind.chipKinds.contains(part.type) ? nil : ShareCardArtwork(asset: part.imageAsset)
	}
}
