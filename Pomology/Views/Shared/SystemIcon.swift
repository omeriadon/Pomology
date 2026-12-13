import ImageIO
import SwiftUI

/// Apple's icon for an OS, loaded from Apple and kept for when there's no connection.
/// The version number stands in until it arrives, or when Apple has no icon.
struct SystemIcon: View {
	@State private var image: CGImage?
	let system: OperatingSystem
	let size: CGFloat

	var body: some View {
		Group {
			if let image {
				Image(decorative: image, scale: 1)
					.resizable()
					.scaledToFit()
			} else {
				placeholder
			}
		}
		.frame(width: size, height: size)
		.accessibilityHidden(true)
		.task(id: system.icon.value) {
			image = nil
			if let url = system.icon.value {
				image = await IconLoader.shared.image(at: url)
			}
		}
	}

	private var placeholder: some View {
		// Apple draws iPhone and iPad icons as rounded squares, and Mac and Watch ones as circles.
		let shape = system.platform == .iOS || system.platform == .iPadOS
			? AnyShape(.rect(cornerRadius: size * 0.22, style: .continuous))
			: AnyShape(.circle)
		return shape
			.fill(.quaternary)
			// Apple's artwork has a little space around it, so this does too.
			.padding(size * 0.05)
			.overlay {
				Text(String(system.version))
					.font(.system(size: size * 0.36, design: .monospaced))
					.foregroundStyle(.secondary)
			}
	}
}

private actor IconLoader {
	static let shared = IconLoader()

	private let session: URLSession
	private var images: [URL: CGImage] = [:]

	private init() {
		let configuration = URLSessionConfiguration.default
		configuration.urlCache = URLCache(memoryCapacity: 8 << 20, diskCapacity: 64 << 20, directory: .cachesDirectory.appending(path: "Icons"))
		// Apple's icons for a version don't change, so a saved copy is always good.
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
