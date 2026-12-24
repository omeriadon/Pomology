import SwiftUI

/// A line drawing of a device, to scale. It's built in millimetres and holds paths in points, so every diagram on the device page shares the same shapes and styling.
struct DiagramArt {
	struct Layer {
		var path: Path
		/// How strongly the shape is filled and outlined, as an opacity of the text colour.
		var fill = 0.0
		var stroke = 0.0
		var lineWidth: CGFloat = 1.25
		/// Rubs out what's underneath first, so a part in front never shows the lines of a part behind it.
		var hidesBelow = false
		/// An SF Symbol drawn to fill the path's bounds, in place of the path.
		var symbol: String?
		/// Lettering centred in the path's bounds, sized to their height, in place of the path.
		var text: String?
	}

	/// A display to mark with its diagonal.
	struct Display {
		/// Its lit area, with its real corners.
		let path: Path
		let inches: Double
	}

	enum Edge { case leading, trailing, top, bottom }

	/// The size of what's measured, in points. Buttons and bumps can stick out past it.
	let size: CGSize
	/// Points for each millimetre.
	let scale: CGFloat
	private(set) var layers: [Layer] = []
	private(set) var displays: [Display] = []
	private(set) var clip: CGRect?

	init(width: Double, height: Double, scale: CGFloat) {
		size = CGSize(width: width * scale, height: height * scale)
		self.scale = scale
	}

	// MARK: Millimetres to points

	func point(_ x: Double, _ y: Double) -> CGPoint {
		CGPoint(x: x * scale, y: y * scale)
	}

	func rect(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> CGRect {
		CGRect(x: x * scale, y: y * scale, width: width * scale, height: height * scale)
	}

	func rounded(_ x: Double, _ y: Double, _ width: Double, _ height: Double, radius: Double) -> Path {
		RoundedRectangle(cornerRadius: min(radius, min(width, height) / 2) * scale, style: .continuous).path(in: rect(x, y, width, height))
	}

	func uneven(_ x: Double, _ y: Double, _ width: Double, _ height: Double, topLeft: Double, bottomLeft: Double, bottomRight: Double, topRight: Double) -> Path {
		UnevenRoundedRectangle(
			topLeadingRadius: topLeft * scale, bottomLeadingRadius: bottomLeft * scale,
			bottomTrailingRadius: bottomRight * scale, topTrailingRadius: topRight * scale, style: .continuous
		).path(in: rect(x, y, width, height))
	}

	func cornered(_ x: Double, _ y: Double, _ width: Double, _ height: Double, profile: [CGPoint]?, radius: Double) -> Path {
		CornerOutline(profile: profile?.map { point($0.x, $0.y) }, radius: radius * scale).path(in: rect(x, y, width, height))
	}

	func circle(_ x: Double, _ y: Double, diameter: Double) -> Path {
		Path(ellipseIn: rect(x - diameter / 2, y - diameter / 2, diameter, diameter))
	}

	func ellipse(_ x: Double, _ y: Double, _ width: Double, _ height: Double, degrees: Double = 0) -> Path {
		turned(Path(ellipseIn: rect(x - width / 2, y - height / 2, width, height)), about: (x, y), degrees: degrees)
	}

	func capsule(_ x: Double, _ y: Double, _ width: Double, _ height: Double, degrees: Double = 0) -> Path {
		turned(Capsule().path(in: rect(x - width / 2, y - height / 2, width, height)), about: (x, y), degrees: degrees)
	}

	func turned(_ path: Path, about centre: (Double, Double), degrees: Double) -> Path {
		guard degrees != 0 else { return path }
		let middle = point(centre.0, centre.1)
		return path.applying(CGAffineTransform(translationX: middle.x, y: middle.y).rotated(by: degrees * .pi / 180).translatedBy(x: -middle.x, y: -middle.y))
	}

	func line(_ points: [(Double, Double)]) -> Path {
		Path { path in
			path.addLines(points.map { point($0.0, $0.1) })
		}
	}

	func polygon(_ points: [(Double, Double)]) -> Path {
		var path = line(points)
		path.closeSubpath()
		return path
	}

	/// A smooth curve through points, open or closed.
	func curve(_ points: [(Double, Double)], closed: Bool = true) -> Path {
		let placed = points.map { point($0.0, $0.1) }
		let count = placed.count
		guard count > 2 else { return line(points) }
		func at(_ index: Int) -> CGPoint {
			closed ? placed[(index + count) % count] : placed[min(max(index, 0), count - 1)]
		}
		return Path { path in
			path.move(to: placed[0])
			for index in 0 ..< (closed ? count : count - 1) {
				let before = at(index - 1), start = at(index), end = at(index + 1), after = at(index + 2)
				// Tangents weighted by the gaps between points, so uneven spacing doesn't make the curve overshoot.
				let first = max(hypot(start.x - before.x, start.y - before.y), 0.001), middle = max(hypot(end.x - start.x, end.y - start.y), 0.001), last = max(hypot(after.x - end.x, after.y - end.y), 0.001)
				let leaving = CGVector(dx: (end.x - before.x) / (first + middle), dy: (end.y - before.y) / (first + middle))
				let arriving = CGVector(dx: (after.x - start.x) / (middle + last), dy: (after.y - start.y) / (middle + last))
				path.addCurve(
					to: end,
					control1: CGPoint(x: start.x + leaving.dx * middle / 3, y: start.y + leaving.dy * middle / 3),
					control2: CGPoint(x: end.x - arriving.dx * middle / 3, y: end.y - arriving.dy * middle / 3)
				)
			}
			if closed { path.closeSubpath() }
		}
	}

	// MARK: Styles

	/// A solid part of the enclosure.
	mutating func body(_ path: Path, fill: Double = 0.06) {
		layers.append(Layer(path: path, fill: fill, stroke: 0.42, hidesBelow: true))
	}

	/// The lit part of a display.
	mutating func screen(_ path: Path) {
		layers.append(Layer(path: path, fill: 0.055, stroke: 0.2, lineWidth: 0.75))
	}

	/// A seam, key or other fine line.
	mutating func detail(_ path: Path, fill: Double = 0, stroke: Double = 0.22) {
		layers.append(Layer(path: path, fill: fill, stroke: stroke, lineWidth: 0.75))
	}

	/// An opening, sensor or port.
	mutating func dark(_ path: Path, fill: Double = 0.34) {
		layers.append(Layer(path: path, fill: fill))
	}

	mutating func symbol(_ name: String, in rect: CGRect, opacity: Double) {
		layers.append(Layer(path: Path(rect), fill: opacity, symbol: name))
	}

	mutating func text(_ string: String, in rect: CGRect, opacity: Double) {
		layers.append(Layer(path: Path(rect), fill: opacity, text: string))
	}

	/// A button standing out from an edge. Real ones stick out by about half a millimetre, too little to see at this size, so they're drawn taller. Add it before the body it belongs to.
	mutating func bump(_ edge: Edge, at position: Double, from centre: Double, half: Double, rise: CGFloat = 2.2) {
		let middle = centre * scale, length = max(half * 2 * scale, 4), depth: CGFloat = 5
		let rect = switch edge {
			case .leading: CGRect(x: position * scale - rise, y: middle - length / 2, width: depth, height: length)
			case .trailing: CGRect(x: position * scale + rise - depth, y: middle - length / 2, width: depth, height: length)
			case .top: CGRect(x: middle - length / 2, y: position * scale - rise, width: length, height: depth)
			case .bottom: CGRect(x: middle - length / 2, y: position * scale + rise - depth, width: length, height: depth)
		}
		layers.append(Layer(path: RoundedRectangle(cornerRadius: 1.2, style: .continuous).path(in: rect), fill: 0.2, stroke: 0.42, lineWidth: 1, hidesBelow: true))
	}

	mutating func display(_ path: Path, inches: Double?) {
		guard let inches else { return }
		displays.append(Display(path: path, inches: inches))
	}

	/// Cuts off what's past the bottom edge, and the right edge too for a corner of a larger device.
	mutating func crop(to size: CGSize, trailing: Bool) {
		clip = CGRect(x: -20, y: -20, width: size.width + (trailing ? 20 : 40), height: size.height + 20)
	}

	/// The drawing turned a quarter anticlockwise, so its right edge is on top.
	func turnedLeft() -> DiagramArt {
		let turn = CGAffineTransform(a: 0, b: -1, c: 1, d: 0, tx: 0, ty: size.width)
		var turned = DiagramArt(width: size.height / scale, height: size.width / scale, scale: scale)
		turned.layers = layers.map { layer in
			var moved = layer
			moved.path = layer.path.applying(turn)
			return moved
		}
		return turned
	}

	/// The drawing flipped left to right, so a device drawn from the front can be seen from the back.
	func mirrored() -> DiagramArt {
		let flip = CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: size.width, ty: 0)
		var mirrored = self
		mirrored.layers = layers.map { layer in
			var moved = layer
			moved.path = layer.path.applying(flip)
			return moved
		}
		mirrored.displays = displays.map { Display(path: $0.path.applying(flip), inches: $0.inches) }
		return mirrored
	}

	/// Adds another drawing's layers, moved by this many points.
	mutating func add(_ other: DiagramArt, x: CGFloat, y: CGFloat) {
		let move = CGAffineTransform(translationX: x, y: y)
		layers += other.layers.map { layer in
			var moved = layer
			moved.path = layer.path.applying(move)
			return moved
		}
		displays += other.displays.map { Display(path: $0.path.applying(move), inches: $0.inches) }
	}
}

/// Draws a device's line drawing. Its frame is the measured size, so rules placed beside it line up.
struct DiagramArtView: View {
	/// Room for buttons and line widths outside the measured size.
	private static let margin: CGFloat = 16

	let art: DiagramArt
	var showsDiagonal = true

	var body: some View {
		Canvas { context, _ in
			context.translateBy(x: Self.margin, y: Self.margin)
			if let clip = art.clip { context.clip(to: Path(clip)) }
			for layer in art.layers {
				if let symbol = layer.symbol {
					var faded = context
					faded.opacity = layer.fill
					faded.draw(context.resolve(Image(systemName: symbol)), in: layer.path.boundingRect)
					continue
				}
				if let text = layer.text {
					let bounds = layer.path.boundingRect
					context.draw(
						Text(verbatim: text).font(.system(size: bounds.height, weight: .semibold)).foregroundStyle(.primary.opacity(layer.fill)),
						at: CGPoint(x: bounds.midX, y: bounds.midY)
					)
					continue
				}
				if layer.hidesBelow {
					var eraser = context
					eraser.blendMode = .destinationOut
					eraser.fill(layer.path, with: .color(.black))
				}
				if layer.fill > 0 {
					context.fill(layer.path, with: .color(.primary.opacity(layer.fill)))
				}
				if layer.stroke > 0 {
					context.stroke(layer.path, with: .color(.primary.opacity(layer.stroke)), style: StrokeStyle(lineWidth: layer.lineWidth, lineCap: .round, lineJoin: .round))
				}
			}
			if showsDiagonal {
				for display in art.displays { drawDiagonal(of: display, in: context) }
			}
		}
		.frame(width: art.size.width + Self.margin * 2, height: art.size.height + Self.margin * 2)
		.padding(-Self.margin)
		.accessibilityElement()
		.accessibilityLabel(accessibilityText)
	}

	private var accessibilityText: Text {
		if showsDiagonal, let display = art.displays.first {
			Text("Drawing of the device, with a \(display.inches.formatted(.number.precision(.fractionLength(0 ... 1))))-inch display")
		} else {
			Text("Drawing of the device")
		}
	}

	/// A double-headed arrow along the display's diagonal, with its size in the middle. Always in inches, because that's how displays are sold everywhere.
	private func drawDiagonal(of display: DiagramArt.Display, in context: GraphicsContext) {
		let rect = display.path.boundingRect
		let length = hypot(rect.width, rect.height)
		guard length > 24 else { return }
		let across = rect.width / length, down = -rect.height / length
		let number = display.inches.formatted(.number.precision(.fractionLength(0 ... 1)))
		let label = context.resolve(
			Text(verbatim: "\(number)″")
				.font(.system(size: min(max(length * 0.085, 9), 13), weight: .semibold))
				.foregroundStyle(.primary.opacity(0.75))
		)
		let labelSize = label.measure(in: CGSize(width: 200, height: 50))
		// Where the line leaves the label's box.
		let gap = min((labelSize.width / 2 + 3) / max(abs(across), 0.001), (labelSize.height / 2 + 1) / max(abs(down), 0.001))
		let centre = CGPoint(x: rect.midX, y: rect.midY)
		func along(_ distance: CGFloat, off: CGFloat = 0) -> CGPoint {
			CGPoint(x: centre.x + across * distance - down * off, y: centre.y + down * distance + across * off)
		}
		// As far into each corner as its curve allows, stopping before anything cut out of the display.
		var arrow = Path()
		for side in [CGFloat(1), -1] {
			var reach = gap + 7
			while reach < length / 2 - 3, display.path.contains(along(side * (reach + 4))) { reach += 1 }
			arrow.move(to: along(side * gap))
			arrow.addLine(to: along(side * reach))
			arrow.addLines([along(side * (reach - 4), off: 3), along(side * reach), along(side * (reach - 4), off: -3)])
		}
		context.stroke(arrow, with: .color(.primary.opacity(0.5)), style: StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round))
		context.draw(label, at: centre)
	}
}
