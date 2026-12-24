import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI

/// A picture over the whole card, blurred behind the artwork and coming into focus towards the title.
/// Haze blurs what's on screen, which ImageRenderer can't draw, so Core Image does the same variable blur on the picture itself.
struct ShareCardBackdrop: View {
	let image: CGImage
	/// How far down the card the artwork ends.
	let artShare: CGFloat

	var body: some View {
		Color.black
			.overlay {
				if let blurred = VariableBlur.apply(to: image, clearingFrom: artShare - 0.1, to: artShare + 0.2) {
					Image(decorative: blurred, scale: ShareCardLayout.scale)
						.resizable()
				}
			}
			// Older wallpapers have no dark version, and the text has to read on the brightest of them.
			.overlay {
				LinearGradient(
					stops: [
						.init(color: .clear, location: artShare - 0.15),
						.init(color: .black.opacity(0.45), location: artShare + 0.1),
					],
					startPoint: .top,
					endPoint: .bottom
				)
			}
	}
}

/// A blur whose radius shrinks down the picture, so nothing sharp ever shows through it.
private enum VariableBlur {
	/// Each picture is blurred once, so nothing is worth keeping between them.
	private static let context = CIContext(options: [.cacheIntermediates: false])
	/// In the card's pixels. It's applied twice, which hides the shapes one pass leaves.
	private static let radius: Float = 60

	/// The picture filling a card, fully blurred above `start` and sharp below `end`, both measured down from the top.
	static func apply(to picture: CGImage, clearingFrom start: CGFloat, to end: CGFloat) -> CGImage? {
		let size = CGSize(width: ShareCardLayout.size.width * ShareCardLayout.scale, height: ShareCardLayout.size.height * ShareCardLayout.scale)
		let card = CGRect(origin: .zero, size: size)
		let source = CIImage(cgImage: picture)
		let scale = max(size.width / source.extent.width, size.height / source.extent.height)

		let resize = CIFilter.lanczosScaleTransform()
		// Its edges go on past the frame, so the blur doesn't darken there.
		resize.inputImage = source.clampedToExtent()
		resize.scale = Float(scale)
		resize.aspectRatio = 1
		let filled = resize.outputImage?.transformed(by: CGAffineTransform(
			translationX: (size.width - source.extent.width * scale) / 2,
			y: (size.height - source.extent.height * scale) / 2
		))

		// White is the full radius. Core Image measures up from the bottom.
		let gradient = CIFilter.smoothLinearGradient()
		gradient.point0 = CGPoint(x: 0, y: size.height * (1 - start))
		gradient.color0 = .white
		gradient.point1 = CGPoint(x: 0, y: size.height * (1 - end))
		gradient.color1 = .black
		let mask = gradient.outputImage?.cropped(to: card).clampedToExtent()

		var result = filled
		for _ in 0 ..< 2 {
			let blur = CIFilter.maskedVariableBlur()
			blur.inputImage = result
			blur.mask = mask
			blur.radius = radius
			result = blur.outputImage?.cropped(to: card).clampedToExtent()
		}
		return result.flatMap { draw($0, in: card) }
	}

	/// Draws into memory, which waits until it's done. The picture `createCGImage` returns can still be drawing on the GPU,
	/// and ImageRenderer would then show whatever was in its place before, such as another system's wallpaper.
	private static func draw(_ image: CIImage, in card: CGRect) -> CGImage? {
		guard let space = CGColorSpace(name: CGColorSpace.displayP3),
		      let bitmap = CGContext(
		      	data: nil,
		      	width: Int(card.width),
		      	height: Int(card.height),
		      	bitsPerComponent: 8,
		      	bytesPerRow: 0,
		      	space: space,
		      	bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
		      ),
		      let data = bitmap.data
		else { return nil }
		context.render(image, toBitmap: data, rowBytes: bitmap.bytesPerRow, bounds: card, format: .RGBA8, colorSpace: space)
		return bitmap.makeImage()
	}
}
