import SwiftUI

/// A device photo that's ready at once, or its symbol when the app doesn't have the photo yet.
struct ShareCardPhoto: View {
	let device: Device
	let finish: Finish?

	var body: some View {
		ShareCardPicture(
			artwork: Self.artwork(for: device, finish: finish),
			fallback: Image(systemName: device.artSymbol),
			fallbackPadding: 24
		)
	}

	/// The photo the card shows, so the share sheet can fetch it.
	static func artwork(for device: Device, finish: Finish?) -> ShareCardArtwork? {
		let image = finish.flatMap { device.image(for: $0.name) } ?? device.images?.first
		return ShareCardArtwork(asset: image?.asset, url: image?.value)
	}
}
