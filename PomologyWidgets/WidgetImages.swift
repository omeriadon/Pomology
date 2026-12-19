import SwiftUI
import WidgetKit

#if canImport(UIKit)
	import UIKit
#else
	import AppKit
#endif

/// Loads catalogue artwork at the size a widget needs.
/// Photos aren't in the app any more, so a widget uses the copies the app has already downloaded into the shared app group.
/// A widget has a small memory limit and can't wait for a download, so it shows nothing rather than fetch one.
nonisolated enum WidgetImages {
	private static var containingAppBundle: Bundle {
		CatalogueFiles.appBundle
	}

	private static func fileURL(for asset: String) -> URL? {
		CatalogueFiles.cachedImageURL(asset: asset, dark: false, small: true)
	}

	/// A catalogue asset such as `Events/event-2026-10-14`, scaled to fit within `maxPixels` on its longer side.
	@MainActor
	static func image(named asset: String, maxPixels: CGFloat) -> Image? {
		#if canImport(UIKit)
			let source: UIImage? =
				if let url = fileURL(for: asset) {
					UIImage(contentsOfFile: url.path)
				} else {
					UIImage(named: asset, in: containingAppBundle, compatibleWith: nil)
				}
			guard let source else { return nil }
			let pixels = CGSize(width: source.size.width * source.scale, height: source.size.height * source.scale)
			let factor = min(1, maxPixels / max(pixels.width, pixels.height))
			let target = CGSize(width: (pixels.width * factor).rounded(), height: (pixels.height * factor).rounded())
			let scaled = source.preparingThumbnail(of: CGSize(width: target.width / source.scale, height: target.height / source.scale)) ?? source
			return Image(uiImage: scaled)
		#else
			let source: NSImage? =
				if let url = fileURL(for: asset) {
					NSImage(contentsOf: url)
				} else {
					containingAppBundle.image(forResource: NSImage.Name(asset))
				}
			guard let source else { return nil }
			var rect = CGRect(origin: .zero, size: source.size)
			guard let cgImage = source.cgImage(forProposedRect: &rect, context: nil, hints: nil) else { return Image(nsImage: source) }
			let width = CGFloat(cgImage.width)
			let height = CGFloat(cgImage.height)
			let factor = min(1, maxPixels / max(width, height))
			let size = CGSize(width: (width * factor).rounded(), height: (height * factor).rounded())
			guard let context = CGContext(
				data: nil,
				width: Int(size.width),
				height: Int(size.height),
				bitsPerComponent: 8,
				bytesPerRow: 0,
				space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
				bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
			) else { return Image(nsImage: source) }
			context.interpolationQuality = .high
			context.draw(cgImage, in: CGRect(origin: .zero, size: size))
			guard let scaled = context.makeImage() else { return Image(nsImage: source) }
			return Image(nsImage: NSImage(cgImage: scaled, size: size))
		#endif
	}
}

extension Image {
	/// Keeps a photo in full colour when the widget is tinted, so it doesn't turn into a grey shape.
	func widgetPhoto() -> some View {
		resizable().widgetAccentedRenderingMode(.fullColor)
	}
}
