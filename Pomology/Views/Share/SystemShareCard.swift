import SwiftUI

/// One version of an operating system: its icon, name and the year it was introduced.
struct SystemShareCard: View {
	let system: OperatingSystem

	var body: some View {
		ShowcaseShareCard(title: system.title) {
			SystemShareIcon(system: system)
		} lines: {
			if let year = system.year {
				Text("Introduced \(String(year))")
			}
		}
	}
}

/// A system's icon on a card, with the version number standing in when the app doesn't have it.
struct SystemShareIcon: View {
	let system: OperatingSystem

	var body: some View {
		Group {
			if let image = Self.artwork(for: system)?.readyImage {
				Image(decorative: image, scale: 1)
					.resizable()
					.scaledToFit()
			} else {
				Text(system.key.number)
					.font(.system(size: 80, design: .monospaced))
					.foregroundStyle(.secondary)
			}
		}
		.frame(width: 180, height: 180)
	}

	static func artwork(for system: OperatingSystem) -> ShareCardArtwork? {
		ShareCardArtwork(asset: system.icon.asset, url: system.icon.value)
	}
}
