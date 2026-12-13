import ImageIO
import SwiftUI

/// Artwork from the web, kept on disk so it shows again without a connection.
/// The placeholder shows until it arrives, or when there's no image.
struct RemoteImage<Placeholder: View>: View {
	@State private var image: CGImage?
	let url: URL?
	@ViewBuilder var placeholder: () -> Placeholder

	var body: some View {
		Group {
			if let image {
				Image(decorative: image, scale: 1)
					.resizable()
					.scaledToFit()
			} else {
				placeholder()
			}
		}
		.task(id: url) {
			image = nil
			if let url {
				image = await ImageLoader.shared.image(at: url)
			}
		}
	}
}

/// Fetches each image once. Apple's artwork for a version or a product doesn't change, so a saved copy is always good.
private actor ImageLoader {
	static let shared = ImageLoader()

	private let session: URLSession
	private var images: [URL: CGImage] = [:]

	private init() {
		let configuration = URLSessionConfiguration.default
		configuration.urlCache = URLCache(memoryCapacity: 16 << 20, diskCapacity: 128 << 20, directory: .cachesDirectory.appending(path: "Images"))
		configuration.requestCachePolicy = .returnCacheDataElseLoad
		session = URLSession(configuration: configuration)
	}

	func image(at url: URL) async -> CGImage? {
		if let image = images[url] { return image }
		guard let (data, response) = try? await session.data(from: url),
		      (response as? HTTPURLResponse)?.statusCode == 200,
		      let source = CGImageSourceCreateWithData(data as CFData, nil),
		      let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
		else { return nil }
		images[url] = image
		return image
	}
}
