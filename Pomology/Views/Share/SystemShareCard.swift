import SwiftUI

/// One version of an operating system: its icon, name and year over its wallpaper.
struct SystemShareCard: View {
	let system: OperatingSystem
	/// The system's main wallpaper. Without one, the card is white and black like the rest.
	let wallpaper: Wallpaper?

	var body: some View {
		ShowcaseShareCard(title: system.title, backdrop: Self.backdrop(wallpaper)?.readyImage) {
			SystemShareIcon(system: system)
		} lines: {
			if let year = system.year {
				Text("Introduced \(String(year))")
					.foregroundStyle(.white.opacity(0.85))
			}
		}
	}

	/// The dark version when there is one.
	static func backdrop(_ wallpaper: Wallpaper?) -> ShareCardArtwork? {
		ShareCardArtwork(asset: wallpaper?.darkAsset ?? wallpaper?.asset)
	}
}

/// A system's icon on a card, with the version number standing in when the app doesn't have it.
struct SystemShareIcon: View {
	let system: OperatingSystem
	var size: CGFloat = 180

	var body: some View {
		Group {
			if let image = Self.artwork(for: system)?.readyImage {
				Image(decorative: image, scale: 1)
					.resizable()
					.scaledToFit()
			} else {
				Text(system.key.number)
					.font(.system(size: size * 0.44, design: .monospaced))
					.foregroundStyle(.secondary)
			}
		}
		.frame(width: size, height: size)
	}

	static func artwork(for system: OperatingSystem) -> ShareCardArtwork? {
		ShareCardArtwork(asset: system.icon.asset, url: system.icon.value)
	}
}
