import PomologyAssets
import SwiftUI
import WidgetKit

#if canImport(UIKit)
	import UIKit
#else
	import AppKit
#endif

/// Loads catalogue artwork at the size a widget needs. A widget has a small memory limit,
/// and the photos in the catalogue are far bigger than any widget draws.
nonisolated enum WidgetImages {
	/// A catalogue asset such as `Events/event-2026-10-14`, scaled to fit within `maxPixels` on its longer side.
	@MainActor
	static func image(named asset: String, maxPixels: CGFloat) -> Image? {
		let bundle = PomologyAssets.bundle(for: asset)
		#if canImport(UIKit)
			guard let source = UIImage(named: asset, in: bundle, compatibleWith: nil) else { return nil }
			let pixels = CGSize(width: source.size.width * source.scale, height: source.size.height * source.scale)
			let factor = min(1, maxPixels / max(pixels.width, pixels.height))
			let target = CGSize(width: (pixels.width * factor).rounded(), height: (pixels.height * factor).rounded())
			let scaled = source.preparingThumbnail(of: CGSize(width: target.width / source.scale, height: target.height / source.scale)) ?? source
			return Image(uiImage: scaled)
		#else
			guard let source = bundle.image(forResource: NSImage.Name(asset)) else { return nil }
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
