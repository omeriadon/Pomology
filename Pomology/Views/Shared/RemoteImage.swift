import ImageIO
import SwiftUI

/// Artwork from the web, kept in memory and on disk so it shows again without a connection.
/// The app fetches every photo at startup, so switching between devices doesn't show the placeholder.
struct RemoteImage<Placeholder: View>: View {
	private struct Loaded {
		let url: URL
		let image: CGImage
	}

	@State private var loaded: Loaded?
	let url: URL?
	@ViewBuilder var placeholder: () -> Placeholder

	/// The photo for this address, so one the app already has shows on the first frame.
	private var image: CGImage? {
		guard let url else { return nil }
		if let loaded, loaded.url == url { return loaded.image }
		return ImageStore.shared.image(for: url)
	}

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
			guard let url, image == nil else { return }
			await ImageStore.shared.load(url)
			if let image = ImageStore.shared.image(for: url) {
				loaded = Loaded(url: url, image: image)
			}
		}
	}
}

/// Fetches each photo once, off the main thread, and keeps it in memory.
/// Apple's artwork for a version or a product doesn't change, so a saved copy is always good.
final nonisolated class ImageStore: @unchecked Sendable {
	static let shared = ImageStore()

	private let lock = NSLock()
	private var images: [URL: CGImage] = [:]
	private let session: URLSession

	private init() {
		let configuration = URLSessionConfiguration.default
		configuration.urlCache = URLCache(memoryCapacity: 16 << 20, diskCapacity: 128 << 20, directory: .cachesDirectory.appending(path: "Images"))
		configuration.requestCachePolicy = .returnCacheDataElseLoad
		session = URLSession(configuration: configuration)
	}

	/// A photo the app already has, for showing it without a placeholder.
	func image(for url: URL) -> CGImage? {
		lock.withLock { images[url] }
	}

	/// Fetches one photo and decodes it. Returns at once when the app already has it.
	func load(_ url: URL) async {
		if image(for: url) != nil { return }
		guard let (data, response) = try? await session.data(from: url),
		      (response as? HTTPURLResponse)?.statusCode == 200,
		      let source = CGImageSourceCreateWithData(data as CFData, nil),
		      let image = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
		else { return }
		lock.withLock { images[url] = image }
	}

	/// Fetches every photo the catalogue shows, a few at a time, so the app has them before they're needed.
	func preload(_ urls: [URL]) async {
		var pending = urls.filter { image(for: $0) == nil }
		while !pending.isEmpty {
			let count = min(6, pending.count)
			let batch = pending.prefix(count)
			pending.removeFirst(count)
			await withTaskGroup(of: Void.self) { group in
				for url in batch {
					group.addTask { await self.load(url) }
				}
			}
		}
	}
}
