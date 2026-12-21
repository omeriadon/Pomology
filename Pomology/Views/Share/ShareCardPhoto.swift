import SwiftUI

/// A device photo that's ready at once, or its symbol when the app doesn't have the photo yet.
struct ShareCardPhoto: View {
	let device: Device
	let finish: Finish?

	var body: some View {
		let image = finish.flatMap { device.image(for: $0.name) } ?? device.images?.first
		if let asset = image?.asset {
			Image(catalogueAsset: asset)
				.resizable()
				.scaledToFit()
		} else if let url = image?.value, let photo = ImageStore.shared.image(for: url) {
			Image(decorative: photo, scale: 1)
				.resizable()
				.scaledToFit()
		} else {
			Image(systemName: device.artSymbol)
				.resizable()
				.scaledToFit()
				.foregroundStyle(.secondary)
				.padding(24)
		}
	}
}
