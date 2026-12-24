import SwiftUI

/// The tile itself, drawn in one canvas because long lists are full of them.
struct ChipTile: View {
	let chip: ChipName
	let height: CGFloat
	/// For `ChipBadge`: no logo, so the name fills the tile.
	var isBadge = false

	private var width: CGFloat { height * chip.aspectRatio }

	private var shape: ChipTileShape {
		ChipTileShape(
			radius: max(height * 0.022, min(2.5, height * 0.06)),
			cut: chip.style == .snapdragon ? height * 0.2 : 0
		)
	}

	var body: some View {
		let palette = ChipPalette(chip)
		Canvas { context, size in
			let rect = CGRect(origin: .zero, size: size)
			face(context, rect, palette)
			label(context, rect, palette)
			bevel(context, rect, palette)
		}
		// Apple's badges are set in SF Pro, not the window's monospaced type.
		.fontDesign(.default)
		.frame(width: width, height: height)
		.clipShape(shape)
		.shadow(color: .black.opacity(0.28), radius: height * 0.045, y: height * 0.02)
	}

	private func face(_ context: GraphicsContext, _ rect: CGRect, _ palette: ChipPalette) {
		context.fill(
			Path(rect),
			with: .linearGradient(
				Gradient(colors: palette.face),
				startPoint: rect.origin,
				// Silver is lit from above, the rest from the top left.
				endPoint: CGPoint(x: palette.ink.first == Color(chipHex: 0x101010) ? rect.minX + rect.width * 0.2 : rect.maxX, y: rect.maxY)
			)
		)
		guard palette.glow.count == 5 else { return }
		// Circles around a point past the top right, so the glow curves round the bottom left corner.
		let centre = CGPoint(x: rect.width * 1.1, y: -rect.height * 0.1)
		let radius = hypot(centre.x, rect.height - centre.y)
		let along: [Double] = [0.03, 0.13, 0.18, 0.24, 0.32]
		var stops = zip(along, palette.glow).map { Gradient.Stop(color: $1, location: 1 - $0 * 0.833) }
		stops.insert(Gradient.Stop(color: palette.glow[4].opacity(0), location: 1 - 0.52 * 0.833), at: stops.count)
		stops.reverse()
		context.fill(Path(rect), with: .radialGradient(Gradient(stops: stops), center: centre, startRadius: 0, endRadius: radius))
	}

	private func bevel(_ context: GraphicsContext, _ rect: CGRect, _ palette: ChipPalette) {
		let line = max(0.75, height * 0.012)
		if !palette.halo.isEmpty {
			var soft = context
			soft.addFilter(.blur(radius: height * 0.025))
			soft.stroke(
				shape.path(in: rect),
				with: .conicGradient(Gradient(colors: palette.halo), center: CGPoint(x: rect.midX, y: rect.midY), angle: .degrees(150)),
				lineWidth: height * 0.055
			)
		}
		context.stroke(
			shape.path(in: rect.insetBy(dx: line / 2, dy: line / 2)),
			with: .linearGradient(
				Gradient(colors: palette.rim),
				startPoint: CGPoint(x: rect.minX, y: rect.maxY),
				endPoint: CGPoint(x: rect.maxX, y: rect.minY)
			),
			lineWidth: line
		)
		// A hairline keeps a silver tile's edge on a white page.
		if palette.ink.first == Color(chipHex: 0x101010) {
			context.stroke(shape.path(in: rect), with: .color(.black.opacity(0.22)), lineWidth: max(1, height * 0.008))
		}
	}

	private func label(_ context: GraphicsContext, _ rect: CGRect, _ palette: ChipPalette) {
		let small = height < 64
		let hasTier = chip.tier != nil && (isBadge || height >= 36)
		let caption = hasTier || (!small && chip.caption != nil) ? chip.caption?.uppercased() : nil
		let isLong = chip.title.count > 5
		// Cap heights as a share of the tile, made bigger where the tile is small.
		let nameCap: CGFloat = isBadge ? (hasTier ? 0.31 : 0.34) : isLong ? 0.12 : small ? (hasTier ? 0.235 : 0.25) : 0.19
		let tierCap: CGFloat = isBadge ? 0.17 : small ? 0.15 : 0.10
		let capRatio: CGFloat = 0.705
		var nameSize = height * nameCap / capRatio
		let showsLogo = BrandSymbol.showsAppleLogo && chip.style == .apple && !isLong && !isBadge

		func measured(_ size: CGFloat) -> (name: GraphicsContext.ResolvedText, logo: GraphicsContext.ResolvedText?, nameWidth: CGFloat, logoWidth: CGFloat, gap: CGFloat) {
			let unlimited = CGSize(width: 10000, height: 10000)
			let name = context.resolve(Text(verbatim: chip.title).font(.system(size: size, weight: .semibold)).tracking(size * -0.01))
			let logo = showsLogo ? context.resolve(Text(Image(systemName: "apple.logo")).font(.system(size: size * 1.05, weight: .medium))) : nil
			let logoWidth = logo?.measure(in: unlimited).width ?? 0
			return (name, logo, name.measure(in: unlimited).width, logoWidth, logo == nil ? 0 : size * 0.06)
		}

		var line = measured(nameSize)
		let limit = rect.width * (small ? 0.88 : 0.82)
		let total = line.nameWidth + line.logoWidth + line.gap
		if total > limit {
			nameSize *= limit / total
			line = measured(nameSize)
		}

		let unlimited = CGSize(width: 10000, height: 10000)
		// With a tier under it, the name sits a little high, as on Apple's badges.
		let baseline = rect.height * (caption == nil ? 0.5 : (small ? 0.53 : 0.59)) + (caption == nil ? nameSize * capRatio / 2 : 0)
		var x = rect.midX - (line.nameWidth + line.logoWidth + line.gap) / 2
		let shading = GraphicsContext.Shading.linearGradient(
			Gradient(colors: palette.ink),
			startPoint: CGPoint(x: 0, y: baseline - nameSize * capRatio),
			endPoint: CGPoint(x: 0, y: baseline)
		)
		if var logo = line.logo {
			logo.shading = shading
			context.draw(logo, at: CGPoint(x: x, y: baseline - logo.firstBaseline(in: unlimited)), anchor: .topLeading)
			x += line.logoWidth + line.gap
		}
		var name = line.name
		name.shading = shading
		context.draw(name, at: CGPoint(x: x, y: baseline - name.firstBaseline(in: unlimited)), anchor: .topLeading)

		guard let caption else { return }
		var size = height * tierCap / capRatio
		func captionText(_ size: CGFloat) -> GraphicsContext.ResolvedText {
			context.resolve(Text(verbatim: caption).font(.system(size: size, weight: .semibold)).tracking(size * 0.02))
		}
		var text = captionText(size)
		let width = text.measure(in: unlimited).width
		if width > rect.width * 0.84 {
			size *= rect.width * 0.84 / width
			text = captionText(size)
		}
		let tierWidth = text.measure(in: unlimited).width
		text.shading = .linearGradient(
			Gradient(colors: palette.tierInk),
			startPoint: CGPoint(x: rect.midX - tierWidth / 2, y: 0),
			endPoint: CGPoint(x: rect.midX + tierWidth / 2, y: 0)
		)
		let tierBaseline = baseline + rect.height * (isBadge ? 0.26 : small ? 0.23 : 0.16)
		context.draw(text, at: CGPoint(x: rect.midX - tierWidth / 2, y: tierBaseline - text.firstBaseline(in: unlimited)), anchor: .topLeading)
	}
}

/// A nearly square-cornered tile, or with one corner cut off for a Snapdragon package.
private nonisolated struct ChipTileShape: Shape {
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
		path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.maxY), radius: radius)
		path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.minY), radius: radius)
		path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.minY), radius: radius)
		path.closeSubpath()
		return path
	}
}
