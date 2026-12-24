import SwiftUI

/// The device photo for one finish.
/// The device page and the ownership sheet both use this view, with square frames,
/// so Portal can carry one into the other without stretching it.
struct DevicePhoto: View {
	let device: Device
	let finish: Finish?

	var body: some View {
		if let image = finish.flatMap({ device.image(for: $0.name) }) {
			if let asset = image.asset {
				CatalogueImage(asset: asset, quality: .large) { symbol }
			} else {
				RemoteImage(url: image.value) { symbol }
			}
		} else {
			DeviceArt(device: device)
				// A symbol standing in for a photo would be huge at full size.
				.padding(device.imageAsset == nil ? 60 : 0)
		}
	}

	private var symbol: some View {
		Image(systemName: device.artSymbol)
			.resizable()
			.scaledToFit()
			.foregroundStyle(.secondary)
	}
}
