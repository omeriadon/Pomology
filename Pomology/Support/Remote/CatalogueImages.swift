import ImageIO
import OSLog
import SwiftUI
import Synchronization
#if os(iOS)
	import UIKit
#elseif os(macOS)
	import AppKit
#endif

/// Photos of devices, wallpapers, system icons and event invitations. None ship in the app:
/// each is downloaded the first time it's shown, or ahead of time for collections kept offline, and decoded at the size it's drawn.
nonisolated enum CatalogueImages {
	/// How much of a photo a view needs.
	enum Quality: Hashable, Sendable {
		/// The small copy, for lists and grids.
		case thumbnail
		/// The full file, decoded to a screen's size, for a page's main photo.
		case large
		/// Every pixel, for viewing a wallpaper or saving it.
		case original

		var usesSmallFile: Bool { self == .thumbnail }

		/// The longest side to decode to, in pixels. Decoding smaller keeps memory and scrolling light.
		var maxPixels: Int? {
			switch self {
				case .thumbnail: 640
				case .large: 1800
				case .original: nil
			}
		}
	}

	struct Key: Hashable, Sendable {
		let asset: String
		let dark: Bool
		let quality: Quality
	}

	private final class Box {
		let image: CGImage

		init(_ image: CGImage) {
			self.image = image
		}
	}

	private nonisolated(unsafe) static let memory: NSCache<NSString, Box> = {
		let cache = NSCache<NSString, Box>()
		cache.totalCostLimit = 192 << 20
		return cache
	}()

	private static let downloads = Downloads()
	private static let logger = Logger(subsystem: "Pomology", category: "Images")

	private static func cacheKey(_ key: Key) -> NSString {
		"\(key.asset)|\(key.dark)|\(key.quality)" as NSString
	}

	/// A photo already decoded, for drawing it on the first frame.
	static func memoryImage(for key: Key) -> CGImage? {
		memory.object(forKey: cacheKey(key))?.image
	}

	/// A photo, downloading it first if this device doesn't have it yet. Nil when it can't be had, such as offline on first launch.
	static func image(for key: Key) async -> CGImage? {
		if let image = memoryImage(for: key) {
			return image
		}
		let task = Task.detached(priority: .userInitiated) { () -> CGImage? in
			guard let url = await file(for: key) else {
				return bundledImage(named: key.asset)
			}
			return await onDecodeQueue { decode(url, maxPixels: key.quality.maxPixels) }
		}
		guard let image = await task.value else { return nil }
		memory.setObject(Box(image), forKey: cacheKey(key), cost: image.bytesPerRow * image.height)
		return image
	}

	/// A photo already in memory or on disk, without touching the network. It's read and decoded off the main thread,
	/// and skipped if the view that asked has gone by the time its turn comes, as rows do in a fast scroll.
	static func localImage(for key: Key) async -> CGImage? {
		if let image = memoryImage(for: key) {
			return image
		}
		return await onDecodeQueue {
			// Another view may have asked for the same photo while this one waited.
			if let image = memoryImage(for: key) {
				return image
			}
			if let url = CatalogueFiles.cachedImageURL(asset: key.asset, dark: key.dark, small: key.quality.usesSmallFile),
			   let image = decode(url, maxPixels: key.quality.maxPixels ?? 1800)
			{
				memory.setObject(Box(image), forKey: cacheKey(key), cost: image.bytesPerRow * image.height)
				return image
			}
			return bundledImage(named: key.asset)
		}
	}

	/// A few at a time, so a screen full of photos leaves processor time for scrolling.
	private static let decodeQueue: OperationQueue = {
		let queue = OperationQueue()
		queue.name = "Pomology.decode"
		queue.qualityOfService = .userInitiated
		queue.maxConcurrentOperationCount = max(2, ProcessInfo.processInfo.activeProcessorCount / 2)
		return queue
	}()

	private final class CancelFlag: Sendable {
		let isSet = Atomic(false)
	}

	private static func onDecodeQueue(_ work: @escaping @Sendable () -> CGImage?) async -> CGImage? {
		let cancelled = CancelFlag()
		return await withTaskCancellationHandler {
			await withCheckedContinuation { continuation in
				decodeQueue.addOperation {
					continuation.resume(returning: cancelled.isSet.load(ordering: .relaxed) ? nil : work())
				}
			}
		} onCancel: {
			cancelled.isSet.store(true, ordering: .relaxed)
		}
	}

	/// A photo on disk, without downloading, for places that can't wait, such as Siri's cards.
	static func diskImage(for key: Key) -> CGImage? {
		if let image = memoryImage(for: key) {
			return image
		}
		if let url = CatalogueFiles.cachedImageURL(asset: key.asset, dark: key.dark, small: key.quality.usesSmallFile),
		   let image = decode(url, maxPixels: key.quality.maxPixels ?? 1800)
		{
			memory.setObject(Box(image), forKey: cacheKey(key), cost: image.bytesPerRow * image.height)
			return image
		}
		// Not here yet, so it'll be ready next time.
		Task.detached(priority: .utility) {
			_ = await file(for: key)
		}
		return bundledImage(named: key.asset)
	}

	/// The photo's file on disk, downloaded if needed. A photo kept offline is used at any size. Otherwise the small copy is used when asked for and when one exists.
	static func file(for key: Key) async -> URL? {
		let index = CatalogueFiles.imageIndex()
		guard let entry = index.images[key.asset] else { return nil }
		let file = key.dark ? (entry.dark ?? entry.light) : entry.light
		let offline = CatalogueFiles.offlineImageURL(for: file)
		if FileManager.default.fileExists(atPath: offline.path) {
			return offline
		}
		let small = key.quality.usesSmallFile && file.thumb != nil
		let destination = CatalogueFiles.cachedImageURL(for: file, small: small)
		if FileManager.default.fileExists(atPath: destination.path) {
			return destination
		}
		let source = if small, let thumb = file.thumb {
			RemoteCatalogue.thumbURL(thumb)
		} else {
			RemoteCatalogue.objectURL(file.hash)
		}
		let expectedHash = small ? nil : file.hash
		return await downloads.fetch(source, to: destination, expectedHash: expectedHash) ? destination : nil
	}

	/// Starts downloading photos ahead of when they're shown, such as the next rows of a list.
	static func prefetch(_ keys: [Key]) {
		Task.detached(priority: .utility) {
			for key in keys where memoryImage(for: key) == nil {
				_ = await file(for: key)
			}
		}
	}

	/// Decodes at most `maxPixels` on the longer side, straight from the file, without decoding it full size first.
	static func decode(_ url: URL, maxPixels: Int?) -> CGImage? {
		guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else {
			return nil
		}
		guard let maxPixels else {
			return CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
		}
		if let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
		   let width = properties[kCGImagePropertyPixelWidth] as? Int,
		   let height = properties[kCGImagePropertyPixelHeight] as? Int,
		   max(width, height) <= maxPixels
		{
			return CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
		}
		let options: [CFString: Any] = [
			kCGImageSourceCreateThumbnailFromImageAlways: true,
			kCGImageSourceCreateThumbnailWithTransform: true,
			kCGImageSourceShouldCacheImmediately: true,
			kCGImageSourceThumbnailMaxPixelSize: maxPixels,
		]
		return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
	}

	/// Badges and logos still ship in the app's asset catalogue.
	static func bundledImage(named name: String) -> CGImage? {
		#if os(iOS)
			UIImage(named: name, in: CatalogueFiles.appBundle, compatibleWith: nil)?.cgImage
		#elseif os(macOS)
			var rect = CGRect.zero
			return CatalogueFiles.appBundle.image(forResource: NSImage.Name(name))?.cgImage(forProposedRect: &rect, context: nil, hints: nil)
		#endif
	}

	// MARK: Disk

	static func diskUsage() -> Int64 {
		let files = (try? FileManager.default.contentsOfDirectory(at: CatalogueFiles.imageCache, includingPropertiesForKeys: [.totalFileAllocatedSizeKey])) ?? []
		return files.reduce(0) { total, file in
			total + Int64((try? file.resourceValues(forKeys: [.totalFileAllocatedSizeKey]).totalFileAllocatedSize) ?? 0)
		}
	}

	/// Clears the photos downloaded as they were shown. Photos kept offline stay.
	static func clearDisk() {
		let files = (try? FileManager.default.contentsOfDirectory(at: CatalogueFiles.imageCache, includingPropertiesForKeys: nil)) ?? []
		for file in files {
			try? FileManager.default.removeItem(at: file)
		}
		memory.removeAllObjects()
	}

	/// One download per file, however many views ask for it at once.
	private actor Downloads {
		private var running: [URL: Task<Bool, Never>] = [:]
		private let session: URLSession = {
			let configuration = URLSessionConfiguration.default
			configuration.urlCache = nil
			configuration.timeoutIntervalForRequest = 30
			configuration.httpMaximumConnectionsPerHost = 6
			return URLSession(configuration: configuration)
		}()

		func fetch(_ source: URL, to destination: URL, expectedHash: String?) async -> Bool {
			if let task = running[destination] {
				return await task.value
			}
			let session = session
			let task = Task.detached(priority: .userInitiated) { () -> Bool in
				do {
					let (temporary, response) = try await session.download(from: source)
					guard (response as? HTTPURLResponse)?.statusCode == 200 else {
						try? FileManager.default.removeItem(at: temporary)
						return false
					}
					if let expectedHash {
						let data = try Data(contentsOf: temporary, options: .mappedIfSafe)
						guard RemoteCatalogue.blobHash(data) == expectedHash else {
							try? FileManager.default.removeItem(at: temporary)
							CatalogueImages.logger.error("A photo arrived damaged: \(source.lastPathComponent)")
							return false
						}
					}
					try? FileManager.default.removeItem(at: destination)
					try FileManager.default.moveItem(at: temporary, to: destination)
					return true
				} catch {
					return false
				}
			}
			running[destination] = task
			let result = await task.value
			running[destination] = nil
			return result
		}
	}
}

/// A catalogue photo that fades in once it's ready, with a soft shimmer until then.
struct CatalogueImage<Placeholder: View>: View {
	private struct Loaded {
		let key: CatalogueImages.Key
		let image: CGImage
	}

	/// Loading starts again when the photo list changes, as a photo that wasn't listed yet may be now.
	private struct LoadID: Hashable {
		let key: CatalogueImages.Key
		let imageIndex: String?
	}

	@Environment(\.colorScheme) private var colorScheme
	@State private var loaded: Loaded?
	/// The photo that turned out not to be on this device, so it's being downloaded and the placeholder is up.
	@State private var missing: CatalogueImages.Key?
	let asset: String
	var quality: CatalogueImages.Quality = .thumbnail
	var contentMode: ContentMode = .fit
	@ViewBuilder var placeholder: () -> Placeholder

	private var key: CatalogueImages.Key {
		CatalogueImages.Key(asset: asset, dark: colorScheme == .dark, quality: quality)
	}

	/// The photo for this key, if it's decoded already. Nothing here reads the disk: this runs for every row as it scrolls in.
	private var image: CGImage? {
		if let ready = readyImage { return ready }
		// Switching between light and dark keeps the old one up until the new one is ready.
		if let loaded, loaded.key.asset == asset, loaded.key.quality == quality { return loaded.image }
		return nil
	}

	private var readyImage: CGImage? {
		if let loaded, loaded.key == key { return loaded.image }
		return CatalogueImages.memoryImage(for: key)
	}

	var body: some View {
		let current = image
		let isMissing = missing == key
		ZStack {
			if let current {
				Image(decorative: current, scale: 1)
					.resizable()
					.aspectRatio(contentMode: contentMode)
					.transition(isMissing ? .blurOpacity : .identity)
			} else if isMissing {
				placeholder()
					.transition(.opacity)
			} else {
				// Keeps the space for the moment it takes to read a photo that's already here, so the placeholder never flashes.
				Color.clear
			}
		}
		.animation(isMissing ? .smooth(duration: 0.35) : nil, value: current == nil)
		.task(id: LoadID(key: key, imageIndex: CatalogueStore.shared.state?.imageIndex)) {
			await load(key)
		}
	}

	private func load(_ key: CatalogueImages.Key) async {
		guard readyImage == nil else { return }
		// While the full photo loads, the small copy shows if it's already here.
		let small = CatalogueImages.Key(asset: key.asset, dark: key.dark, quality: .thumbnail)
		let local = await CatalogueImages.localImage(for: small)
		guard !Task.isCancelled else { return }
		if let local {
			loaded = Loaded(key: key, image: local)
			if key.quality == .thumbnail { return }
		} else {
			missing = key
		}
		if let image = await CatalogueImages.image(for: key), !Task.isCancelled {
			loaded = Loaded(key: key, image: image)
		}
	}
}

extension CatalogueImage where Placeholder == CatalogueImagePlaceholder {
	init(_ asset: String, quality: CatalogueImages.Quality = .thumbnail, contentMode: ContentMode = .fit) {
		self.init(asset: asset, quality: quality, contentMode: contentMode) {
			CatalogueImagePlaceholder()
		}
	}
}

extension Image {
	/// A catalogue photo for places that draw once and can't wait, such as Siri's cards. Falls back to the app's asset catalogue.
	init(catalogueAsset asset: String, dark: Bool = false) {
		let key = CatalogueImages.Key(asset: asset, dark: dark, quality: .thumbnail)
		if let image = CatalogueImages.diskImage(for: key) {
			self.init(decorative: image, scale: 1)
		} else {
			self.init(asset, bundle: CatalogueFiles.appBundle)
		}
	}
}
