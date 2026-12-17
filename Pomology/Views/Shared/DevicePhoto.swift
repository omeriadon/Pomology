import PomologyAssets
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
				Image(asset, bundle: PomologyAssets.bundle(for: asset))
					.resizable()
					.scaledToFit()
			} else {
				RemoteImage(url: image.value) { symbol }
			}
		} else {
			DeviceArt(device: device)
		}
	}

	private var symbol: some View {
		Image(systemName: device.artSymbol)
			.resizable()
			.scaledToFit()
			.foregroundStyle(.secondary)
	}
}
