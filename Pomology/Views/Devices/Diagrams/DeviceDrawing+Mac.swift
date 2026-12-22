import SwiftUI

/// Line drawings of Macs and Apple TV, with port positions from Apple's 3D models and support pictures.
extension DeviceDrawing {
	/// A port on a face of a Mac, as a share of the face's width and height.
	struct Port {
		enum Kind { case thunderbolt, usbC, usbA, hdmi, ethernet, headphone, sdCard, magSafe, power }

		let kind: Kind
		let x: Double
		let y: Double
	}

	// MARK: MacBook

	/// The space around a MacBook's display. Its size is known, and the gap above it is measured from Apple's 3D models.
	private static func macBookScreen(_ device: Device, width: Double) -> CGRect? {
		guard let size = device.screenNumber("screenSize"),
		      let pixels = device.screens.first?.specs["resolution"]?.value.numbers, let long = pixels.max(), let short = pixels.min(), long > 0
		else { return nil }
		let ratio = short / long
		let across = size * 25.4 / (1 + ratio * ratio).squareRoot()
		let side = (width - across) / 2
		let top: Double = switch device.screens.first?.specs["cutout"]?.value.string {
			case "Notch": device.line == "macbook-air" ? 5.8 : 4.25
			case "Dynamic Island": 4.1
			default: device.line == "macbook-neo" ? side : side + 3.6
		}
		return CGRect(x: side, y: top, width: across, height: across * ratio)
	}

	/// The lid, seen square on from the display side.
	static func macBookLid(_ device: Device, width: Double, depth: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: width, height: depth, scale: scale)
		drawLid(&art, device, width: width, depth: depth)
		return art
	}

	private static func drawLid(_ art: inout DiagramArt, _ device: Device, width: Double, depth: Double) {
		let profile = DeviceOutline(device)?.profile
		art.body(art.cornered(0, 0, width, depth, profile: profile, radius: 10))
		guard let screen = macBookScreen(device, width: width) else { return }
		let middle = width / 2
		let cutout = device.screens.first?.specs["cutout"]?.value.string
		let rounded = cutout == "Notch" || cutout == "Dynamic Island" ? 3.6 : (device.line == "macbook-neo" ? 5 : 0)
		var lit = art.uneven(screen.minX, screen.minY, screen.width, screen.height, topLeft: rounded, bottomLeft: cutout == "Dynamic Island" ? rounded : 0, bottomRight: cutout == "Dynamic Island" ? rounded : 0, topRight: rounded)
		if cutout == "Notch" {
			let notch = art.uneven(middle - 18.2, screen.minY - 2, 36.4, 8, topLeft: 0, bottomLeft: 1.4, bottomRight: 1.4, topRight: 0)
			lit = lit.subtracting(notch)
			art.screen(lit)
			art.dark(art.circle(middle, screen.minY + 1.6, diameter: 2.6), fill: 0.32)
		} else {
			art.screen(lit)
			if cutout == "Dynamic Island" {
				art.dark(art.capsule(middle, screen.minY + 4.7, 11.7, 6), fill: 0.4)
				art.dark(art.circle(middle + 2.9, screen.minY + 4.7, diameter: 2.4), fill: 0.4)
			} else {
				art.dark(art.circle(middle, screen.minY / 2, diameter: 2.6), fill: 0.32)
			}
		}
		art.display(art.rect(screen.minX, screen.minY, screen.width, screen.height), inches: device.screenNumber("screenSize"))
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

	/// The open Mac laid flat: display straight on, then hinge, keyboard and trackpad. The base starts below the lid.
	static func macBookOpen(_ device: Device, width: Double, depth: Double, scale: CGFloat) -> DiagramArt {
		let lid = depth
		var art = DiagramArt(width: width, height: depth + lid, scale: scale)
		let profile = DeviceOutline(device)?.profile
		let cutout = device.screens.first?.specs["cutout"]?.value.string

		drawLid(&art, device, width: width, depth: lid)
		art.dark(art.rounded(width * 0.14, lid - 2.5, width * 0.72, 5, radius: 1), fill: 0.24)
		art.body(art.cornered(0, lid, width, depth, profile: profile, radius: 10))

		// The keyboard is the same size on every model, so wider ones have more metal on each side.
		let isNeo = device.line == "macbook-neo"
		let board = min(278, width * 0.92), left = (width - board) / 2
		let top = lid + depth * 0.06, height = depth * 0.53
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

	private static func keys(_ art: inout DiagramArt, left: Double, top: Double, width: Double, height: Double, hasTouchBar: Bool) {
		// Widths in key units, for each row.
		let rows: [[Double]] = [
			[1.5] + Array(repeating: 1, count: 13),
			Array(repeating: 1, count: 13) + [1.5],
			[1.5] + Array(repeating: 1, count: 13),
			[1.75] + Array(repeating: 1, count: 11) + [1.75],
			[2.25] + Array(repeating: 1, count: 10) + [2.25],
			[1, 1, 1, 1.25, 5, 1.25, 1, 3],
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
				if index == 5, position == row.count - 1 {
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

	/// Every port on each side, by its distance from the hinge as a share of the base's depth.
	static func macBookPorts(_ device: Device) -> (left: [Port], right: [Port]) {
		func ports(_ x: Double, _ list: [(Port.Kind, Double)]) -> [Port] { list.map { Port(kind: $0.0, x: x, y: $0.1) } }
		let thunderbolt = Int(device.specs["thunderboltPorts"]?.value.number ?? 0)
		let hasMagSafe = device.specs["magSafePort"]?.value.bool == true
		if device.line == "macbook-neo" {
			return (ports(0, [(.usbC, 0.11), (.usbC, 0.185), (.headphone, 0.74)]), [])
		}
		if device.specs["hdmi"]?.value.bool == true {
			let left = ports(0, [(.magSafe, 0.13), (.thunderbolt, 0.21), (.thunderbolt, 0.276), (.headphone, 0.333)])
			let right: [(Port.Kind, Double)] = thunderbolt >= 3 ? [(.hdmi, 0.127), (.thunderbolt, 0.21), (.sdCard, 0.32)] : [(.hdmi, 0.127), (.sdCard, 0.32)]
			return (left, ports(1, right))
		}
		if hasMagSafe {
			return (ports(0, [(.magSafe, 0.106), (.thunderbolt, 0.195), (.thunderbolt, 0.264)]), ports(1, [(.headphone, 0.106)]))
		}
		if thunderbolt >= 4 {
			return (ports(0, [(.thunderbolt, 0.1), (.thunderbolt, 0.165)]), ports(1, [(.headphone, 0.09), (.thunderbolt, 0.14), (.thunderbolt, 0.205)]))
		}
		return (ports(0, [(.thunderbolt, 0.1), (.thunderbolt, 0.171)]), ports(1, [(.headphone, 0.1)]))
	}

	/// How long each port is along an edge, in millimetres.
	static func edgeLength(of kind: Port.Kind) -> Double {
		switch kind {
			case .magSafe: 17
			case .sdCard: 25
			case .hdmi: 15
			case .headphone: 4.5
			default: 9
		}
	}

	// MARK: iMac

	/// From the front: display, chin and stand.
	static func iMacFront(_ device: Device, width: Double, height: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: width, height: height, scale: scale)
		iMacStand(&art, width: width, height: height)
		art.body(art.rounded(0, 0, width, 370, radius: 9))
		art.detail(art.line([(0.8, 317), (width - 0.8, 317)]), stroke: 0.3)
		if let size = device.screenNumber("screenSize"), let pixels = device.screens.first?.specs["resolution"]?.value.numbers, let long = pixels.max(), let short = pixels.min() {
			let ratio = short / long
			let across = size * 25.4 / (1 + ratio * ratio).squareRoot()
			let side = (width - across) / 2
			let rect = art.rect(side, 13.4, across, across * ratio)
			art.screen(Path(rect))
			art.display(rect, inches: size)
			art.dark(art.circle(width / 2, 6.8, diameter: 4.4), fill: 0.32)
		}
		return art
	}

	private static func iMacStand(_ art: inout DiagramArt, width: Double, height: Double) {
		let stand = 130.0, left = (width - stand) / 2
		art.body(art.uneven(left, 340, stand, height - 340, topLeft: 0, bottomLeft: 5, bottomRight: 5, topRight: 0), fill: 0.1)
		art.detail(art.line([(left + 1, height - 8), (left + stand - 1, height - 8)]))
	}

	/// The iMac from behind, with its ports along the bottom.
	static func iMacBack(width: Double, height: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: width, height: height, scale: scale)
		art.body(art.rounded(0, 0, width, 370, radius: 9))
		// The power adapter, which holds the Ethernet port, and its cable.
		art.detail(art.curve([(width / 2 + 11, 333), (390, 372), (408, 430), (432, 448)], closed: false), stroke: 0.42)
		art.body(art.rounded(430, 430, 88, height - 430, radius: 7), fill: 0.1)
		art.dark(art.rounded(iMacAdapterPort.x - 6, iMacAdapterPort.y - 5, 12, 10, radius: 1.5), fill: 0.4)
		// Seen from behind, the stand and its hinge are in front.
		let stand = 130.0, left = (width - stand) / 2
		art.body(art.uneven(left, 274, stand, height - 274, topLeft: 3, bottomLeft: 5, bottomRight: 5, topRight: 3), fill: 0.1)
		art.detail(art.rounded(left, 274, stand, 15, radius: 3))
		art.detail(art.line([(left + 1, height - 8), (left + stand - 1, height - 8)]))
		art.detail(art.circle(width / 2, 333, diameter: 22), fill: 0.1, stroke: 0.3)
		appleLogo(&art, middle: width / 2, y: 128, width: 66, opacity: 0.32)
		for port in iMacPorts where port.kind == .thunderbolt {
			art.dark(art.capsule(port.x * width, port.y * height, max(3.4, 2.2 / scale), max(9, 5 / scale)), fill: 0.45)
		}
		return art
	}

	/// Where Ethernet goes into the power adapter on the desk, in millimetres.
	static let iMacAdapterPort = (x: 474.0, y: 446.0)

	/// The four Thunderbolt ports seen from behind, and the headphone jack in the edge.
	static let iMacPorts: [Port] = [0.15, 0.177, 0.204, 0.232].map { Port(kind: .thunderbolt, x: $0, y: 0.745) }
		+ [Port(kind: .headphone, x: 1, y: 0.765)]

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
		let height = width * 1.2
		art.symbol("apple.logo", in: art.rect(middle - width / 2, y - height / 2, width, height), opacity: opacity)
	}

	/// The ports on the front and back of a box, seen facing each side, from Apple's 3D models and support pictures.
	static func boxPorts(_ device: Device) -> (front: [Port], back: [Port]) {
		switch device.line {
			case "mac-mini":
				(
					[Port(kind: .usbC, x: 0.213, y: 0.55), Port(kind: .usbC, x: 0.328, y: 0.55), Port(kind: .headphone, x: 0.78, y: 0.55)],
					[
						Port(kind: .power, x: 0.25, y: 0.58), Port(kind: .ethernet, x: 0.42, y: 0.56), Port(kind: .hdmi, x: 0.57, y: 0.58),
						Port(kind: .thunderbolt, x: 0.68, y: 0.58), Port(kind: .thunderbolt, x: 0.75, y: 0.58), Port(kind: .thunderbolt, x: 0.82, y: 0.58),
					]
				)
			case "mac-studio":
				(
					[Port(kind: .usbC, x: 0.17, y: 0.745), Port(kind: .usbC, x: 0.243, y: 0.745), Port(kind: .sdCard, x: 0.378, y: 0.745)],
					[0.16, 0.21, 0.26, 0.31].map { Port(kind: .thunderbolt, x: $0, y: 0.745) } + [
						Port(kind: .ethernet, x: 0.385, y: 0.735), Port(kind: .power, x: 0.5, y: 0.745),
						Port(kind: .usbA, x: 0.605, y: 0.745), Port(kind: .usbA, x: 0.67, y: 0.745),
						Port(kind: .hdmi, x: 0.75, y: 0.745), Port(kind: .headphone, x: 0.84, y: 0.745),
					]
				)
			default:
				switch device.id {
					case "apple-tv-1st-generation":
						([], [Port(kind: .power, x: 0.14, y: 0.5), Port(kind: .ethernet, x: 0.38, y: 0.5), Port(kind: .hdmi, x: 0.5, y: 0.52)])
					case "apple-tv-2nd-generation", "apple-tv-3rd-generation":
						([], [Port(kind: .power, x: 0.22, y: 0.5), Port(kind: .hdmi, x: 0.44, y: 0.45), Port(kind: .ethernet, x: 0.78, y: 0.5)])
					case "apple-tv-4k-3rd-generation", "apple-tv-4k-4th-generation":
						([], [Port(kind: .power, x: 0.24, y: 0.47), Port(kind: .ethernet, x: 0.5, y: 0.44), Port(kind: .hdmi, x: 0.745, y: 0.47)])
					default:
						([], [Port(kind: .power, x: 0.265, y: 0.66), Port(kind: .hdmi, x: 0.5, y: 0.66), Port(kind: .ethernet, x: 0.727, y: 0.59)])
				}
		}
	}

	/// A box's front or back with every port drawn facing the reader.
	static func boxWithPorts(_ device: Device, width: Double, height: Double, isBack: Bool, scale: CGFloat) -> DiagramArt {
		var art = boxFace(device, width: width, height: height, scale: scale)
		let ports = boxPorts(device)
		if isBack, device.line == "mac-studio" {
			// The vent across the top half.
			art.detail(speaker(art, x: width * 0.09, y: height * 0.09, width: width * 0.82, height: height * 0.42), fill: 0.2, stroke: 0)
			art.detail(art.circle(width * 0.905, height * 0.745, diameter: 9), stroke: 0.42)
		}
		if !isBack {
			let light = device.line == "mac-studio" ? (0.83, 0.745) : (0.69, 0.55)
			art.dark(art.circle(width * light.0, height * light.1, diameter: 2), fill: 0.3)
		}
		if isBack {
			switch device.id {
				case "apple-tv-1st-generation":
					// USB, then component video, analogue audio and optical audio.
					art.detail(art.rounded(width * 0.25, height * 0.42, 6, 12, radius: 1), fill: 0.12, stroke: 0.3)
					for x in [0.6, 0.66, 0.72, 0.79, 0.85] { art.detail(art.circle(width * x, height * 0.5, diameter: 8), fill: 0.12, stroke: 0.3) }
					art.detail(art.rounded(width * 0.9, height * 0.4, 7, 7, radius: 1.4), fill: 0.12, stroke: 0.3)
				case "apple-tv-2nd-generation", "apple-tv-3rd-generation":
					art.detail(art.rounded(width * 0.4, height * 0.68, 7.5, 2.6, radius: 1), fill: 0.12, stroke: 0.3)
					art.detail(art.circle(width * 0.61, height * 0.5, diameter: 6), fill: 0.12, stroke: 0.3)
				case "apple-tv-hd-4th-generation":
					art.detail(art.capsule(width * 0.5, height * 0.82, 8.6, 2.8), fill: 0.12, stroke: 0.3)
				default: break
			}
		}
		for port in isBack ? ports.back : ports.front { draw(port, on: &art, width: width, height: height, isTV: device.category == "appletv") }
		return art
	}

	private static func draw(_ port: Port, on art: inout DiagramArt, width: Double, height: Double, isTV: Bool) {
		let x = port.x * width, y = port.y * height
		switch port.kind {
			case .thunderbolt, .usbC:
				art.detail(art.capsule(x, y, 3.6, 9.4), fill: 0.34, stroke: 0.42)
			case .usbA:
				art.detail(art.rounded(x - 3, y - 6.8, 6, 13.6, radius: 0.8), fill: 0.12, stroke: 0.42)
				art.dark(art.rounded(x - 1.7, y - 5.4, 1.6, 10.8, radius: 0.3), fill: 0.3)
			case .hdmi:
				art.detail(art.polygon([(x - 7.5, y - 2.7), (x + 7.5, y - 2.7), (x + 7.5, y + 0.8), (x + 5.6, y + 2.8), (x - 5.6, y + 2.8), (x - 7.5, y + 0.8)]), fill: 0.12, stroke: 0.42)
				art.dark(art.rounded(x - 5.4, y - 0.9, 10.8, 1.3, radius: 0.5), fill: 0.34)
			case .ethernet:
				art.detail(art.rounded(x - 6.6, y - 5.6, 13.2, 11.2, radius: 1), fill: 0.1, stroke: 0.42)
				art.dark(art.polygon([(x - 2.4, y - 4.4), (x + 2.4, y - 4.4), (x + 2.4, y - 2.8), (x + 4.6, y - 2.8), (x + 4.6, y + 4), (x - 4.6, y + 4), (x - 4.6, y - 2.8), (x - 2.4, y - 2.8)]), fill: 0.24)
			case .headphone:
				art.detail(art.circle(x, y, diameter: 5), fill: 0.34, stroke: 0.42)
			case .sdCard:
				art.detail(art.capsule(x, y, 26, 3), fill: 0.34, stroke: 0.42)
			case .power:
				let half = isTV ? 5.0 : 6.0
				let size = isTV ? 7.4 : 9.6
				art.detail(art.circle(x - half + 1, y, diameter: size).union(art.circle(x + half - 1, y, diameter: size)).union(art.rounded(x - half + 1, y - size * 0.32, (half - 1) * 2, size * 0.64, radius: 0)), fill: 0.1, stroke: 0.42)
				for offset in [-half + 1, half - 1] { art.dark(art.circle(x + offset, y, diameter: 2.6), fill: 0.4) }
			case .magSafe:
				break
		}
	}
}
