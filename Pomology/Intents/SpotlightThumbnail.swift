import AppIntents
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// The photo shown beside a result in Spotlight and Siri. Those run outside the app, so they're handed the picture itself
/// rather than a file in the app's folders.
nonisolated enum SpotlightThumbnail {
	private nonisolated(unsafe) static let cache = NSCache<NSString, NSData>()

	/// Downloads the small copy of any photo this device doesn't have yet, a few at a time. Without this, only photos
	/// that have already been on screen would show.
	static func download(_ assets: [String]) async {
		await withTaskGroup(of: Void.self) { group in
			var waiting = Set(assets).makeIterator()
			func next() {
				guard let asset = waiting.next() else { return }
				group.addTask {
					_ = await CatalogueImages.file(for: .init(asset: asset, dark: false, quality: .thumbnail))
				}
			}
			for _ in 0 ..< 8 {
				next()
			}
			while await group.next() != nil {
				next()
			}
		}
	}

	/// A small PNG of the photo, which keeps its transparent background. Nil when the photo isn't on this device.
	static func data(for asset: String?) -> Data? {
		guard let asset else { return nil }
		if let data = cache.object(forKey: asset as NSString) {
			return data as Data
		}
		guard let url = CatalogueFiles.cachedImageURL(asset: asset, dark: false, small: true),
		      let image = CatalogueImages.decode(url, maxPixels: 240)
		else { return nil }
		let data = NSMutableData()
		guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
		CGImageDestinationAddImage(destination, image, nil)
		guard CGImageDestinationFinalize(destination) else { return nil }
		cache.setObject(data, forKey: asset as NSString)
		return data as Data
	}

	/// The photo, or the symbol when there's none to show.
	static func image(for asset: String?, symbol: String) -> DisplayRepresentation.Image {
		if let data = data(for: asset) {
			DisplayRepresentation.Image(data: data)
		} else {
			DisplayRepresentation.Image(systemName: symbol)
		}
	}
}
