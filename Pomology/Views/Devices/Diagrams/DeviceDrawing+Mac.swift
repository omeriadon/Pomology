import SwiftUI

/// Line drawings of Macs and Apple TV.
extension DeviceDrawing {
	// MARK: MacBook

	/// The lid, seen square on from the display side.
	static func macBookLid(_ device: Device, width: Double, depth: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: width, height: depth, scale: scale)
		drawLid(&art, device, width: width, depth: depth)
		return art
	}

	private static func drawLid(_ art: inout DiagramArt, _ device: Device, width: Double, depth: Double) {
		let profile = DeviceOutline(device)?.profile
		art.body(art.cornered(0, 0, width, depth, profile: profile, radius: 10))
		guard let display = device.part(.display, on: .front), let spot = display.centre, let across = display.width, let down = display.height else { return }
		let radius = display.radius ?? 0, hasIsland = device.part(.dynamicIsland, on: .front) != nil
		// Only a display with a Dynamic Island is rounded at the bottom.
		let whole = art.uneven(
			spot.x - across / 2, spot.y - down / 2, across, down,
			topLeft: radius, bottomLeft: hasIsland ? radius : 0, bottomRight: hasIsland ? radius : 0, topRight: radius
		)
		var lit = whole
		for notch in device.parts(.notch, on: .front) {
			guard let centre = notch.centre, let across = notch.width, let down = notch.height else { continue }
			let corner = notch.radius ?? 0
			lit = lit.subtracting(art.uneven(centre.x - across / 2, centre.y - down / 2 - 2, across, down + 2, topLeft: 0, bottomLeft: corner, bottomRight: corner, topRight: 0))
		}
		art.screen(lit)
		for part in device.parts(on: .front) where part.kind == .dynamicIsland || part.kind == .frontCamera {
			guard let centre = part.centre, let across = part.width, let down = part.height else { continue }
			art.dark(art.capsule(centre.x, centre.y, across, down), fill: hasIsland ? 0.4 : 0.32)
		}
		art.display(whole, inches: device.screenNumber("screenSize"))
	}

	/// The closed Mac from the front edge: lid over base, with the notch for opening it.
	static func macBookFrontEdge(_ device: Device, width: Double, height: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: width, height: height, scale: scale)
		let isWedge = device.line == "macbook-air" && device.specs["magSafePort"]?.value.bool != true
		if isWedge {
			art.body(art.uneven(0, 0, width, height, topLeft: 2.5, bottomLeft: height * 0.7, bottomRight: height * 0.7, topRight: 2.5))
		} else {
			art.body(art.uneven(0, 0, width, height, topLeft: 2.5, bottomLeft: 5, bottomRight: 5, topRight: 2.5))
		}
		let lid = min(4.6, height * 0.36)
		art.detail(art.line([(0.6, lid), (width - 0.6, lid)]), stroke: 0.3)
		art.dark(art.uneven(width / 2 - 27, lid, 54, min(2.6, height * 0.2), topLeft: 0, bottomLeft: 1.2, bottomRight: 1.2, topRight: 0), fill: 0.22)
		return art
	}

	/// How thick the upright lid is drawn, seen from above. A real one is about 4 mm, too thin to see at this size.
	static func macBookLidThickness(scale: CGFloat) -> Double { max(4, 5 / scale) }

	/// The open Mac from above: the lid stands straight up at the hinge, so only its top edge shows, then the keyboard and trackpad.
	static func macBookOpen(_ device: Device, width: Double, depth: Double, scale: CGFloat) -> DiagramArt {
		let lid = macBookLidThickness(scale: scale)
		var art = DiagramArt(width: width, height: depth + lid, scale: scale)
		let profile = DeviceOutline(device)?.profile
		let cutout = device.screens.first?.specs["cutout"]?.value.string

		art.body(art.cornered(0, lid, width, depth, profile: profile, radius: 10))
		art.body(art.rounded(0, 0, width, lid, radius: lid * 0.35), fill: 0.22)

		// The keyboard is the same size on every model, so wider ones have more metal on each side.
		let isNeo = device.line == "macbook-neo"
		let board = min(278, width * 0.92), left = (width - board) / 2
		let top = lid + depth * 0.075, height = depth * 0.515
		art.detail(art.rounded(left, top, board, height, radius: 3), fill: isNeo ? 0.02 : 0.07)
		keys(&art, left: left + 1.6, top: top + 1.6, width: board - 3.2, height: height - 3.2, hasTouchBar: device.line == "macbook-pro" && cutout == "None")
		if left > 28 {
			for x in [left - 18, width - left + 6] {
				art.detail(speaker(art, x: x, y: top + 2, width: 12, height: height - 4), fill: 0.26, stroke: 0)
			}
		}
		let pad = isNeo ? width * 0.39 : (width > 340 ? 160 : width * 0.42)
		art.detail(art.rounded((width - pad) / 2, lid + depth * 0.608, pad, depth * 0.365, radius: 4), fill: 0.02, stroke: 0.3)
		art.dark(art.uneven(width * 0.41, lid + depth - 2.8, width * 0.18, 2.4, topLeft: 1.6, bottomLeft: 0, bottomRight: 0, topRight: 1.6), fill: 0.2)
		return art
	}

	private static func speaker(_ art: DiagramArt, x: Double, y: Double, width: Double, height: Double) -> Path {
		var path = Path()
		let step = 3 / art.scale
		for row in stride(from: 0, through: height, by: step) {
			for column in stride(from: 0, through: width, by: step) {
				path.addEllipse(in: CGRect(x: (x + column) * art.scale - 0.4, y: (y + row) * art.scale - 0.4, width: 0.8, height: 0.8))
			}
		}
		return path
	}

	/// Six rows of keys, filling a rectangle. A keyboard with a numeric keypad has its arrows apart, so it gives its own bottom row.
	static func keys(_ art: inout DiagramArt, left: Double, top: Double, width: Double, height: Double, hasTouchBar: Bool, bottomRow: [Double]? = nil) {
		// Widths in key units, for each row.
		let rows: [[Double]] = [
			[1.5] + Array(repeating: 1, count: 13),
			Array(repeating: 1, count: 13) + [1.5],
			[1.5] + Array(repeating: 1, count: 13),
			[1.75] + Array(repeating: 1, count: 11) + [1.75],
			[2.25] + Array(repeating: 1, count: 10) + [2.25],
			bottomRow ?? [1, 1, 1, 1.25, 5, 1.25, 1, 3],
		]
		var path = Path()
		let gap = max(1.6, 0.9 / art.scale)
		let rowHeight = height / 6
		for (index, row) in rows.enumerated() {
			let unit = width / row.reduce(0, +)
			let y = top + Double(index) * rowHeight
			if index == 0, hasTouchBar {
				path.addPath(art.rounded(left + gap / 2, y + gap / 2, width - unit * 1.1 - gap, rowHeight - gap, radius: 1.2))
				path.addPath(art.rounded(left + width - unit + gap / 2, y + gap / 2, unit - gap, rowHeight - gap, radius: 1.2))
				continue
			}
			var x = left
			for (position, key) in row.enumerated() {
				if index == 5, position == row.count - 1, bottomRow == nil {
					// Arrow keys: half-height up and down between left and right.
					let third = key * unit / 3
					let half = rowHeight / 2
					for (column, isUpper) in [(0, false), (1, true), (1, false), (2, false)] {
						path.addPath(art.rounded(x + Double(column) * third + gap / 2, y + (isUpper ? gap / 2 : half), third - gap, half - gap / 2, radius: 0.8))
					}
				} else {
					path.addPath(art.rounded(x + gap / 2, y + gap / 2, key * unit - gap, rowHeight - gap, radius: 1.4))
				}
				x += key * unit
			}
		}
		art.detail(path, fill: 0.13, stroke: 0)
	}

	// MARK: iMac

	/// From the front: display, chin and stand.
	static func iMacFront(_ device: Device, width: Double, height: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: width, height: height, scale: scale)
		iMacStand(&art, width: width, height: height)
		art.body(art.rounded(0, 0, width, 370, radius: 9))
		art.detail(art.line([(0.8, 317), (width - 0.8, 317)]), stroke: 0.3)
		if let display = device.part(.display, on: .front), let centre = display.centre, let across = display.width, let down = display.height {
			let lit = Path(art.rect(centre.x - across / 2, centre.y - down / 2, across, down))
			art.screen(lit)
			art.display(lit, inches: device.screenNumber("screenSize"))
		}
		if let camera = device.part(.frontCamera, on: .front), let centre = camera.centre, let size = camera.width {
			art.dark(art.circle(centre.x, centre.y, diameter: size), fill: 0.32)
		}
		return art
	}

	private static func iMacStand(_ art: inout DiagramArt, width: Double, height: Double) {
		let stand = 130.0, left = (width - stand) / 2
		art.body(art.uneven(left, 340, stand, height - 340, topLeft: 0, bottomLeft: 5, bottomRight: 5, topRight: 0), fill: 0.1)
		art.detail(art.line([(left + 1, height - 8), (left + stand - 1, height - 8)]))
	}

	/// The iMac from behind, with its ports along the bottom.
	static func iMacBack(_ device: Device, width: Double, height: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: width, height: height, scale: scale)
		art.body(art.rounded(0, 0, width, 370, radius: 9))
		// The power adapter on the desk, and its cable. Ethernet goes into the adapter.
		art.detail(art.curve([(width / 2 + 11, 333), (390, 372), (408, 430), (432, 448)], closed: false), stroke: 0.42)
		art.body(art.rounded(430, 430, 88, height - 430, radius: 7), fill: 0.1)
		if device.part(.ethernet, on: .powerAdapter) != nil {
			art.dark(art.rounded(iMacAdapterPort.x - 6, iMacAdapterPort.y - 5, 12, 10, radius: 1.5), fill: 0.4)
		}
		// Seen from behind, the stand and its hinge are in front.
		let stand = 130.0, left = (width - stand) / 2
		art.body(art.uneven(left, 274, stand, height - 274, topLeft: 3, bottomLeft: 5, bottomRight: 5, topRight: 3), fill: 0.1)
		art.detail(art.rounded(left, 274, stand, 15, radius: 3))
		art.detail(art.line([(left + 1, height - 8), (left + stand - 1, height - 8)]))
		art.detail(art.circle(width / 2, 333, diameter: 22), fill: 0.1, stroke: 0.3)
		appleLogo(&art, middle: width / 2, y: 128, width: 66, opacity: 0.32)
		for port in device.parts(.thunderbolt, on: .back) {
			guard let centre = port.centre, let across = port.width, let down = port.height else { continue }
			art.dark(art.capsule(centre.x, centre.y, max(across, 2.2 / scale), max(down, 5 / scale)), fill: 0.45)
		}
		return art
	}

	/// Where the power adapter's Ethernet port is in the drawing. The adapter can go anywhere on the desk.
	static let iMacAdapterPort = (x: 474.0, y: 446.0)

	/// From the side: the thin display leaning on its hinge, and the foot.
	static func iMacSide(depth: Double, height: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: depth, height: height, scale: scale)
		art.body(art.polygon([(72, 281), (80, 281), (124, 454), (115, 454)]), fill: 0.12)
		art.body(art.rounded(0, height - 8, depth, 8, radius: 3), fill: 0.12)
		art.body(art.circle(77, 279, diameter: 17), fill: 0.12)
		art.body(art.turned(art.rounded(70.2, -1.8, 11.5, 373, radius: 3), about: (76, 185.5), degrees: 7.6))
		return art
	}

	// MARK: Mac mini, Mac Studio and Apple TV

	/// A small box from the front, back or side: straight walls over a narrower foot.
	static func boxFace(_ device: Device, width: Double, height: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: width, height: height, scale: scale)
		let shape: (wall: Double, shoulder: Double, foot: Double, corner: Double) = switch device.line {
			case "mac-mini": (0.865, 0.06, 0.123, 1.5)
			case "mac-studio": (0.912, 0.047, 0.115, 2)
			default: device.id == "apple-tv-1st-generation" ? (0.93, 0.02, 0.05, 5) : (0.905, 0.03, 0.095, 2.5)
		}
		let wall = height * shape.wall
		art.body(Path { path in
			path.move(to: art.point(width * shape.shoulder, wall - 1))
			path.addLine(to: art.point(width * (1 - shape.shoulder), wall - 1))
			path.addLine(to: art.point(width * (1 - shape.shoulder), wall))
			path.addLine(to: art.point(width * (1 - shape.foot), height))
			path.addLine(to: art.point(width * shape.foot, height))
			path.addLine(to: art.point(width * shape.shoulder, wall))
			path.closeSubpath()
		}, fill: 0.16)
		art.body(art.uneven(0, 0, width, wall, topLeft: shape.corner, bottomLeft: 0.6, bottomRight: 0.6, topRight: shape.corner))
		return art
	}

	static func boxTop(_ device: Device, width: Double, depth: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: width, height: depth, scale: scale)
		let isTV = device.category == "appletv"
		art.body(art.cornered(0, 0, width, depth, profile: isTV ? nil : DeviceOutline(device)?.profile, radius: width * (device.id == "apple-tv-1st-generation" ? 0.15 : 0.23)))
		// The "tv" beside it is part of the same logo.
		guard BrandSymbol.showsAppleLogo else { return art }
		if isTV, !["apple-tv-4k-3rd-generation", "apple-tv-4k-4th-generation"].contains(device.id) {
			// The logo and "tv" side by side. Since the third Apple TV 4K it's only the logo.
			let unit = width / 100
			appleLogo(&art, middle: width / 2 - unit * 11.5, y: depth / 2 - unit * 1.2, width: unit * 19, opacity: 0.55)
			let left = width / 2 + unit * 1.5, foot = depth / 2 + unit * 9.4
			let stroke = unit * 2.7 * scale
			let letters = Path { path in
				path.move(to: art.point(left + unit * 3.6, foot - unit * 17))
				path.addLine(to: art.point(left + unit * 3.6, foot - unit * 4))
				path.addQuadCurve(to: art.point(left + unit * 7.4, foot - unit * 1.2), control: art.point(left + unit * 3.6, foot - unit * 1.2))
				path.addLines([art.point(left + unit * 0.4, foot - unit * 12.2), art.point(left + unit * 7.4, foot - unit * 12.2)])
				path.addLines([art.point(left + unit * 10.6, foot - unit * 12.2), art.point(left + unit * 15.3, foot - unit * 1.2), art.point(left + unit * 20, foot - unit * 12.2)])
			}
			art.dark(letters.strokedPath(StrokeStyle(lineWidth: stroke, lineCap: .butt, lineJoin: .round)), fill: 0.55)
		} else {
			appleLogo(&art, middle: width / 2, y: depth / 2 - width * 0.005, width: width * (isTV ? 0.27 : 0.25), opacity: 0.55)
		}
		return art
	}

	/// The Apple logo, centred on a point. The symbol is a little taller than it is wide.
	static func appleLogo(_ art: inout DiagramArt, middle: Double, y: Double, width: Double, opacity: Double) {
		guard BrandSymbol.showsAppleLogo else { return }
		let height = width * 1.2
		art.symbol("apple.logo", in: art.rect(middle - width / 2, y - height / 2, width, height), opacity: opacity)
	}

	/// A box's front or back with every port drawn facing the reader.
	static func boxWithPorts(_ device: Device, width: Double, height: Double, isBack: Bool, scale: CGFloat) -> DiagramArt {
		var art = boxFace(device, width: width, height: height, scale: scale)
		if isBack, device.line == "mac-studio" {
			// The vent across the top half.
			art.detail(speaker(art, x: width * 0.09, y: height * 0.09, width: width * 0.82, height: height * 0.42), fill: 0.2, stroke: 0)
		}
		for part in device.parts(on: isBack ? .back : .front) { draw(part, on: &art) }
		return art
	}

	private static func draw(_ part: LayoutPart, on art: inout DiagramArt) {
		guard let centre = part.centre, let width = part.width, let height = part.height else { return }
		let x = centre.x, y = centre.y, right = width / 2, low = height / 2
		switch part.kind {
			case .thunderbolt, .usbC, .sdCard, .headphone:
				art.detail(art.capsule(x, y, width, height), fill: 0.34, stroke: 0.42)
			case .usbA:
				art.detail(art.rounded(x - right, y - low, width, height, radius: 0.8), fill: 0.12, stroke: 0.42)
				art.dark(art.rounded(x - right * 0.57, y - low * 0.8, width * 0.27, height * 0.8, radius: 0.3), fill: 0.3)
			case .hdmi:
				art.detail(art.polygon([(x - right, y - low), (x + right, y - low), (x + right, y + low * 0.3), (x + right * 0.75, y + low), (x - right * 0.75, y + low), (x - right, y + low * 0.3)]), fill: 0.12, stroke: 0.42)
				art.dark(art.rounded(x - right * 0.72, y - low * 0.33, width * 0.72, height * 0.24, radius: 0.5), fill: 0.34)
			case .ethernet:
				art.detail(art.rounded(x - right, y - low, width, height, radius: 1), fill: 0.1, stroke: 0.42)
				let inner: [(Double, Double)] = [(-0.36, -0.79), (0.36, -0.79), (0.36, -0.5), (0.7, -0.5), (0.7, 0.71), (-0.7, 0.71), (-0.7, -0.5), (-0.36, -0.5)]
				art.dark(art.polygon(inner.map { (x + $0.0 * right, y + $0.1 * low) }), fill: 0.24)
			case .powerPort:
				// Two round pins in a figure of eight.
				let pin = right - low
				let shape = art.circle(x - pin, y, diameter: height).union(art.circle(x + pin, y, diameter: height)).union(art.rounded(x - pin, y - height * 0.32, pin * 2, height * 0.64, radius: 0))
				art.detail(shape, fill: 0.1, stroke: 0.42)
				for side in [-pin, pin] { art.dark(art.circle(x + side, y, diameter: 2.6), fill: 0.4) }
			case .power:
				art.detail(art.capsule(x, y, width, height), stroke: 0.42)
			case .statusLight:
				art.dark(art.capsule(x, y, width, height), fill: 0.3)
			case .componentVideo, .audio, .opticalAudio, .service:
				let isRound = part.kind != .service && part.kind != .opticalAudio
				art.detail(art.rounded(x - right, y - low, width, height, radius: isRound ? right : 1.2), fill: 0.12, stroke: 0.3)
			default: break
		}
	}
}
