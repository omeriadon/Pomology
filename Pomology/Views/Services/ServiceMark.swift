import SwiftUI

/// A service's or feature's picture: its real icon, or else its symbol, or else nothing.
/// With nothing it still takes its space, so rows that have one line up with rows that don't.
struct ServiceMark: View {
	let icon: String?
	let symbol: String?
	let size: CGFloat
	var quality: CatalogueImages.Quality = .thumbnail

	var body: some View {
		Group {
			if let icon {
				// The artwork has its own shape, so it isn't tinted or clipped.
				CatalogueImage(asset: icon, quality: quality) { glyph }
			} else {
				glyph
			}
		}
		.frame(width: size, height: size)
		.accessibilityHidden(true)
	}

	@ViewBuilder private var glyph: some View {
		if let symbol {
			Image(anySymbol: symbol)
				.resizable()
				.scaledToFit()
				.padding(size * 0.1)
				// Two sets of books side by side would be tiny in a square, so this one spills into the space around it.
				.frame(width: symbol == "books.vertical.divided" ? size * 1.5 : size)
		} else {
			Color.clear
		}
	}
}

extension Image {
	/// A symbol named by the data: the system's, or else one of our own in the asset catalogue.
	init(anySymbol name: String) {
		#if os(macOS)
			let isSystem = NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil
		#else
			let isSystem = UIImage(systemName: name) != nil
		#endif
		if isSystem {
			self.init(systemName: name)
		} else {
			self.init(name)
		}
	}
}

extension Service {
	var hasMark: Bool { icon != nil || symbol != nil }
}

extension Service.Feature {
	var hasMark: Bool { icon != nil || symbol != nil }
}
