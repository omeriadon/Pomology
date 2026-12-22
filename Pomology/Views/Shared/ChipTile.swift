import SwiftUI

/// The tile itself: base colour, corner glow, a faint die drawing and the label.
struct ChipTile<Content: View>: View {
	let palette: ChipPalette
	let width: CGFloat
	let height: CGFloat
	/// The corner cut off the package. Zero gives Apple's rounded corners.
	var cut: CGFloat = 0
	let content: Content

	init(palette: ChipPalette, width: CGFloat, height: CGFloat, cut: CGFloat = 0, @ViewBuilder content: () -> Content) {
		self.palette = palette
		self.width = width
		self.height = height
		self.cut = cut
		self.content = content()
	}

	private var side: CGFloat { min(width, height) }
	private var shape: ChipTileShape {
		ChipTileShape(radius: side * (cut > 0 ? 0.05 : 0.07), cut: cut)
	}

	var body: some View {
		ZStack {
			ChipTileBackground(palette: palette, width: width, height: height)
			if height >= 44 {
				// Fades out towards the middle. The gradient is the line's own colour, as a mask costs a pass per tile.
				DieFloorplan()
					.stroke(
						RadialGradient(
							stops: [
								.init(color: palette.ink.opacity(0), location: 0.5),
								.init(color: palette.ink.opacity(0.22), location: 1),
							],
							center: .center,
							startRadius: 0,
							endRadius: side * 0.62
						),
						lineWidth: max(0.5, side * 0.006)
					)
					.padding(side * 0.06)
			}
			content
				.padding(.horizontal, width * 0.06)
		}
		.frame(width: width, height: height)
		.overlay {
			shape.stroke(rim, lineWidth: max(1, side * 0.016))
		}
		.clipShape(shape)
		.shadow(color: .black.opacity(0.18), radius: height * 0.06, y: height * 0.02)
	}

	private var rim: LinearGradient {
		if palette.matte {
			LinearGradient(
				stops: [
					.init(color: .white.opacity(0.3), location: 0),
					.init(color: .white.opacity(0.06), location: 0.5),
					.init(color: .white.opacity(0.14), location: 1),
				],
				startPoint: .topLeading,
				endPoint: .bottomTrailing
			)
		} else {
			LinearGradient(
				stops: [
					.init(color: palette.corner, location: 0),
					.init(color: palette.rim, location: 0.3),
					.init(color: palette.rim.opacity(0.45), location: 0.62),
					.init(color: palette.rim, location: 1),
				],
				startPoint: .bottomLeading,
				endPoint: .topTrailing
			)
		}
	}
}

private struct ChipTileBackground: View {
	let palette: ChipPalette
	let width: CGFloat
	let height: CGFloat

	var body: some View {
		if palette.matte {
			LinearGradient(
				colors: ChipPalette.matteBase,
				startPoint: .topLeading,
				endPoint: .bottomTrailing
			)
		} else {
			let radius = (width * width + height * height).squareRoot() * 0.62
			ZStack {
				LinearGradient(
					colors: [palette.shadow, ChipPalette.glowBase],
					startPoint: .topTrailing,
					endPoint: .bottomLeading
				)
				RadialGradient(
					stops: [
						.init(color: palette.corner.opacity(0.9), location: 0),
						.init(color: palette.mid.opacity(0.85), location: 0.18),
						.init(color: palette.deep.opacity(0.7), location: 0.4),
						.init(color: .clear, location: 0.72),
					],
					center: .bottomLeading,
					startRadius: 0,
					endRadius: radius
				)
			}
		}
	}
}

/// A tile with rounded corners, or with one corner cut off for a Snapdragon package.
private struct ChipTileShape: Shape {
	let radius: CGFloat
	var cut: CGFloat = 0

	func path(in rect: CGRect) -> Path {
		guard cut > 0 else {
			return Path(roundedRect: rect, cornerRadius: radius, style: .continuous)
		}
		var path = Path()
		path.move(to: CGPoint(x: rect.minX + radius, y: rect.minY))
		path.addLine(to: CGPoint(x: rect.maxX - cut, y: rect.minY))
		path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + cut))
		path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
		path.addQuadCurve(
			to: CGPoint(x: rect.maxX - radius, y: rect.maxY),
			control: CGPoint(x: rect.maxX, y: rect.maxY)
		)
		path.addLine(to: CGPoint(x: rect.minX + radius, y: rect.maxY))
		path.addQuadCurve(
			to: CGPoint(x: rect.minX, y: rect.maxY - radius),
			control: CGPoint(x: rect.minX, y: rect.maxY)
		)
		path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
		path.addQuadCurve(
			to: CGPoint(x: rect.minX + radius, y: rect.minY),
			control: CGPoint(x: rect.minX, y: rect.minY)
		)
		path.closeSubpath()
		return path
	}
}

/// The blocks of a die, drawn faintly behind the name.
private struct DieFloorplan: Shape {
	private static let blocks: [(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat)] = [
		(0.06, 0.06, 0.32, 0.18), (0.42, 0.06, 0.18, 0.18), (0.64, 0.06, 0.30, 0.18),
		(0.06, 0.28, 0.18, 0.22), (0.28, 0.28, 0.32, 0.22), (0.64, 0.28, 0.30, 0.22),
		(0.06, 0.54, 0.46, 0.16), (0.56, 0.54, 0.18, 0.16), (0.78, 0.54, 0.16, 0.16),
		(0.06, 0.74, 0.18, 0.20), (0.28, 0.74, 0.32, 0.20), (0.64, 0.74, 0.30, 0.20),
	]

	func path(in rect: CGRect) -> Path {
		var path = Path()
		let corner = min(rect.width, rect.height) * 0.02
		for block in Self.blocks {
			let frame = CGRect(
				x: rect.minX + block.x * rect.width,
				y: rect.minY + block.y * rect.height,
				width: block.width * rect.width,
				height: block.height * rect.height
			)
			path.addRoundedRect(in: frame, cornerSize: CGSize(width: corner, height: corner))
		}
		return path
	}
}
