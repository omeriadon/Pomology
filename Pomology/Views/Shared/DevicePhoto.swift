import PomologyAssets
import SwiftUI
#if os(iOS)
	import UIKit
#elseif os(macOS)
	import AppKit
#endif

extension Image {
	/// Loads a catalogue image from a verbatim file in `PomologyAssets` or falls back to `Assets.xcassets`.
	init(catalogueAsset asset: String) {
		if let url = PomologyAssets.fileURL(for: asset) {
			#if os(iOS)
				if let uiImage = UIImage(contentsOfFile: url.path) {
					self.init(uiImage: uiImage)
					return
				}
			#elseif os(macOS)
				if let nsImage = NSImage(contentsOf: url) {
					self.init(nsImage: nsImage)
					return
				}
			#endif
		}
		self.init(asset, bundle: PomologyAssets.bundle(for: asset))
	}
}

/// The device photo for one finish.
/// The device page and the ownership sheet both use this view, with square frames,
/// so Portal can carry one into the other without stretching it.
struct DevicePhoto: View {
	let device: Device
	let finish: Finish?

	var body: some View {
		if let image = finish.flatMap({ device.image(for: $0.name) }) {
			if let asset = image.asset {
				Image(catalogueAsset: asset)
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
