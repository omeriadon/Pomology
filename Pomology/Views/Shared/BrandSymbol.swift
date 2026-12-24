import SwiftUI

/// Logos that belong to other companies aren't in the app, so a plain system symbol takes each one's place.
/// The artwork is kept in `Withheld/Bundled.xcassets`, outside the app. `Docs/withheld-content.md` says how to bring one back.
nonisolated enum BrandSymbol {
	/// The system symbol drawn for each of our own symbols that's a logo. Remove a line once its artwork is back in the app.
	static let standIns = [
		"apple.logo.tvscreen": "calendar",
		"apple.music.lossless": "waveform",
		"apple.podcasts": "mic",
		"bluetooth": "dot.radiowaves.left.and.right",
		"dolby.logo": "hifispeaker",
		"findmy": "location.circle",
		"firewire": "cable.connector.horizontal",
		"nfc": "wave.3.right",
		"nfc.app": "wave.3.right",
		"thunderbolt": "bolt.horizontal",
		"usb": "cable.connector",
	]

	/// Whether drawings of devices and chips have the Apple logo on them.
	static let showsAppleLogo = false
}

extension Image {
	/// One of our own symbols, or its stand-in when it's a logo the app leaves out.
	init(custom name: String) {
		if let standIn = BrandSymbol.standIns[name] {
			self.init(systemName: standIn)
		} else {
			self.init(name)
		}
	}
}
