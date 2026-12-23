import SwiftUI

/// A picture a card draws, from the catalogue's photos or the web.
enum ShareCardArtwork: Hashable {
	case asset(String)
	case url(URL)

	/// The catalogue's copy when there is one, otherwise the web address.
	init?(asset: String?, url: URL? = nil) {
		if let asset {
			self = .asset(asset)
		} else if let url {
			self = .url(url)
		} else {
			return nil
		}
	}

	/// The picture, if the app has it already. A card is white behind its artwork, so it's always the light one.
	var readyImage: CGImage? {
		switch self {
			case let .asset(asset):
				CatalogueImages.memoryImage(for: largeKey(asset))
					?? CatalogueImages.diskImage(for: CatalogueImages.Key(asset: asset, dark: false, quality: .thumbnail))
			case let .url(url):
				ImageStore.shared.image(for: url)
		}
	}

	/// Fetches the picture at full quality. True when it wasn't already here and now is.
	func load() async -> Bool {
		switch self {
			case let .asset(asset):
				let key = largeKey(asset)
				guard CatalogueImages.memoryImage(for: key) == nil else { return false }
				return await CatalogueImages.image(for: key) != nil
			case let .url(url):
				guard ImageStore.shared.image(for: url) == nil else { return false }
				await ImageStore.shared.load(url)
				return ImageStore.shared.image(for: url) != nil
		}
	}

	private func largeKey(_ asset: String) -> CatalogueImages.Key {
		CatalogueImages.Key(asset: asset, dark: false, quality: .large)
	}
}

/// A picture that's ready at once, or a symbol when the app doesn't have it.
struct ShareCardPicture: View {
	let artwork: ShareCardArtwork?
	let fallback: Image
	var fallbackPadding: CGFloat = 50

	var body: some View {
		if let image = artwork?.readyImage {
			Image(decorative: image, scale: 1)
				.resizable()
				.scaledToFit()
		} else {
			fallback
				.resizable()
				.scaledToFit()
				.foregroundStyle(.secondary)
				.padding(fallbackPadding)
		}
	}
}
