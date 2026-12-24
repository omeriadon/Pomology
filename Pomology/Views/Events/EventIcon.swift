import SwiftUI

/// Circular event emblem cropped from Apple's invitation artwork, falling back to the events symbol.
struct EventIcon: View {
	let asset: String?
	let size: CGFloat
	var quality: CatalogueImages.Quality = .thumbnail

	init(event: PastEvent, size: CGFloat, quality: CatalogueImages.Quality = .thumbnail) {
		asset = event.icon?.asset
		self.size = size
		self.quality = quality
	}

	init(event: ConfirmedEvent, size: CGFloat, quality: CatalogueImages.Quality = .thumbnail) {
		asset = event.icon?.asset
		self.size = size
		self.quality = quality
	}

	init(asset: String?, size: CGFloat, quality: CatalogueImages.Quality = .thumbnail) {
		self.asset = asset
		self.size = size
		self.quality = quality
	}

	var body: some View {
		if let asset {
			CatalogueImage(asset: asset, quality: quality, contentMode: .fill) {
				fallback
			}
			.frame(width: size, height: size)
			.clipShape(Circle())
			.overlay(Circle().strokeBorder(Color.secondary.opacity(0.18), lineWidth: 1))
		} else {
			fallback
				.frame(width: size, height: size)
		}
	}

	private var fallback: some View {
		Image(custom: AppTab.eventsSymbol)
			.font(.system(size: size * 0.62))
			.foregroundStyle(.primary)
	}
}
