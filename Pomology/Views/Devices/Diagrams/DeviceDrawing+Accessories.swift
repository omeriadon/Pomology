import SwiftUI

/// What an accessory looks like. Only ones listed here are drawn, so a new one is never drawn as something it isn't.
enum AccessoryShape {
	case keyboard(hasKeypad: Bool, hasTouchID: Bool)
	case mouse, trackpad, firstTrackpad, chargingDock
	case whiteRemote, aluminiumRemote, firstSiriRemote, siriRemote
	case cinemaDisplay(Cinema), ledDisplay(LED), studioDisplay(isXDR: Bool), proDisplay

	/// Proportions measured from each one's photo, as fractions of its width or height.
	struct Cinema {
		let panel, side, neck, foot: Double
	}

	struct LED {
		let panel, side, neck, foot: Double
	}

	init?(id: String) {
		switch id {
			case "magic-keyboard", "magic-keyboard-usb-c": self = .keyboard(hasKeypad: false, hasTouchID: false)
			case "magic-keyboard-with-touch-id-usb-c": self = .keyboard(hasKeypad: false, hasTouchID: true)
			case "magic-keyboard-with-numeric-keypad": self = .keyboard(hasKeypad: true, hasTouchID: false)
			case "magic-keyboard-with-touch-id-and-numeric-keypad-usb-c": self = .keyboard(hasKeypad: true, hasTouchID: true)
			case "magic-mouse", "magic-mouse-2", "magic-mouse-usb-c": self = .mouse
			case "magic-trackpad-2", "magic-trackpad-usb-c": self = .trackpad
			case "magic-trackpad": self = .firstTrackpad
			case "apple-watch-magnetic-charging-dock": self = .chargingDock
			case "apple-remote-white": self = .whiteRemote
			case "apple-remote-aluminium": self = .aluminiumRemote
			case "siri-remote-1st-generation": self = .firstSiriRemote
			case "siri-remote-2nd-generation", "siri-remote-3rd-generation", "siri-remote-4th-generation": self = .siriRemote
			case "cinema-display-20-inch": self = .cinemaDisplay(Cinema(panel: 0.788, side: 0.035, neck: 0.246, foot: 0.353))
			case "cinema-hd-display-23-inch": self = .cinemaDisplay(Cinema(panel: 0.815, side: 0.035, neck: 0.22, foot: 0.324))
			case "cinema-hd-display-30-inch": self = .cinemaDisplay(Cinema(panel: 0.842, side: 0.031, neck: 0.212, foot: 0.314))
			case "led-cinema-display-24-inch": self = .ledDisplay(LED(panel: 0.79, side: 0.043, neck: 0.21, foot: 0.295))
			case "led-cinema-display-27-inch", "thunderbolt-display": self = .ledDisplay(LED(panel: 0.795, side: 0.04, neck: 0.225, foot: 0.31))
			case "studio-display", "studio-display-2026": self = .studioDisplay(isXDR: false)
			case "studio-display-xdr": self = .studioDisplay(isXDR: true)
			case "pro-display-xdr": self = .proDisplay
			default: return nil
		}
	}

	/// Keyboards, mice, trackpads and the dock lie on a desk, so their width and depth are seen from above.
	var liesFlat: Bool {
		switch self {
			case .keyboard, .mouse, .trackpad, .firstTrackpad, .chargingDock: true
			default: false
		}
	}
}

/// Line drawings of accessories, from their photos.
extension DeviceDrawing {
	// MARK: Lying flat

	/// From above, with the back at the top.
	static func accessoryTop(_ shape: AccessoryShape, width: Double, depth: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: width, height: depth, scale: scale)
		switch shape {
			case let .keyboard(hasKeypad, hasTouchID):
				keyboard(&art, width: width, depth: depth, hasKeypad: hasKeypad, hasTouchID: hasTouchID)
			case .mouse:
				art.body(art.curve([
					(width / 2, 0), (width * 0.85, depth * 0.03), (width * 0.98, depth * 0.16), (width, depth * 0.36), (width, depth * 0.64),
					(width * 0.97, depth * 0.85), (width * 0.83, depth * 0.97), (width / 2, depth), (width * 0.17, depth * 0.97), (width * 0.03, depth * 0.85),
					(0, depth * 0.64), (0, depth * 0.36), (width * 0.02, depth * 0.16), (width * 0.15, depth * 0.03),
				]))
				appleLogo(&art, middle: width / 2, y: depth * 0.78, width: width * 0.19, opacity: 0.35)
			case .trackpad:
				art.body(art.rounded(0, 0, width, depth, radius: 9))
				art.screen(art.rounded(2, 2, width - 4, depth - 4, radius: 7.5))
			case .firstTrackpad:
				art.body(art.rounded(0, 0, width, depth, radius: 8))
				// The battery tube along the back, with its cap at one end.
				art.detail(art.rounded(0, 0, width, 19, radius: 8), fill: 0.12, stroke: 0.42)
				art.detail(art.line([(width - 11, 0.8), (width - 11, 18.2)]))
				art.screen(art.rounded(2.5, 21, width - 5, depth - 23.5, radius: 5))
			case .chargingDock:
				let middle = width / 2
				art.body(art.circle(middle, depth / 2, diameter: width))
				art.detail(art.circle(middle, depth / 2, diameter: width * 0.95))
				// The magnetic charger in the middle.
				art.body(art.circle(middle, depth / 2, diameter: 32), fill: 0.1)
				art.detail(art.circle(middle, depth / 2, diameter: 22))
			default: break
		}
		return art
	}

	/// The thin edge, seen from the right with the back at the top, so the desk is on the right.
	static func accessoryEdge(_ shape: AccessoryShape, height: Double, depth: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: height, height: depth, scale: scale)
		switch shape {
			case .keyboard, .trackpad:
				// A wedge that's thinnest at the front.
				art.body(art.polygon([(0, 0), (height, 0), (height, depth), (height * 0.6, depth)]), fill: 0.12)
			case .mouse:
				// The aluminium base, then the white shell over it.
				art.body(art.polygon([(height - 6, 0), (height, 8), (height, depth - 8), (height - 6, depth)]), fill: 0.2)
				art.body(Path { path in
					path.move(to: art.point(height - 6, 0))
					path.addCurve(to: art.point(0, depth * 0.53), control1: art.point(height * 0.3, depth * 0.08), control2: art.point(0, depth * 0.3))
					path.addCurve(to: art.point(height - 6, depth), control1: art.point(0, depth * 0.78), control2: art.point(height * 0.3, depth * 0.94))
					path.closeSubpath()
				})
			case .chargingDock:
				art.body(art.uneven(0, 0, height, depth, topLeft: height * 0.8, bottomLeft: height * 0.8, bottomRight: 3, topRight: 3))
			default: break
		}
		return art
	}

	private static func keyboard(_ art: inout DiagramArt, width: Double, depth: Double, hasKeypad: Bool, hasTouchID: Bool) {
		art.body(art.rounded(0, 0, width, depth, radius: 7))
		let top = 3.0, height = depth - 6, row = height / 6
		// With a keypad, the letters stop where the three columns of navigation keys start.
		let main = hasKeypad ? 273.4 : width - 4.4
		let left = hasKeypad ? 2.9 : 2.2
		keys(&art, left: left, top: top, width: main, height: height, hasTouchBar: false, bottomRow: hasKeypad ? [1, 1, 1, 1.25, 6, 1.5, 1.25, 1.5] : nil)
		if hasTouchID {
			let unit = main / 14.5
			art.detail(art.circle(left + main - unit / 2, top + row / 2, diameter: min(unit, row) * 0.62), stroke: 0.42)
		}
		guard hasKeypad else { return }

		var path = Path()
		let pitch = 19.0, gap = 2.2
		func key(_ x: Double, _ line: Int, columns: Double = 1, rows: Double = 1) {
			path.addPath(art.rounded(x + gap / 2, top + Double(line) * row + gap / 2, pitch * columns - gap, row * rows - gap, radius: 1.4))
		}
		// Navigation keys, with the arrows below them.
		let navigation = 280.8
		for line in 0 ..< 3 {
			for column in 0 ..< 3 { key(navigation + Double(column) * pitch, line) }
		}
		key(navigation + pitch, 4)
		for column in 0 ..< 3 { key(navigation + Double(column) * pitch, 5) }
		// The keypad.
		let keypad = width - 2.9 - pitch * 4
		for line in 0 ..< 4 {
			for column in 0 ..< 4 { key(keypad + Double(column) * pitch, line) }
		}
		for column in 0 ..< 3 { key(keypad + Double(column) * pitch, 4) }
		key(keypad + pitch * 3, 4, rows: 2)
		key(keypad, 5, columns: 2)
		key(keypad + pitch * 2, 5)
		art.detail(path, fill: 0.13, stroke: 0)
	}

	// MARK: Remotes

	static func remoteFront(_ shape: AccessoryShape, width: Double, length: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: width, height: length, scale: scale)
		let middle = width / 2
		// A symbol is stretched to its box, so a narrow one needs a narrow box.
		func symbol(_ name: String, _ x: Double, _ y: Double, size: Double, narrowness: Double = 1) {
			art.symbol(name, in: art.rect(x - size * narrowness / 2, y - size / 2, size * narrowness, size), opacity: 0.6)
		}
		// Too thin to stretch, so these two are drawn.
		func plus(_ x: Double, _ y: Double, size: Double) {
			minus(x, y, size: size)
			art.detail(art.line([(x, y - size / 2), (x, y + size / 2)]), stroke: 0.6)
		}
		func minus(_ x: Double, _ y: Double, size: Double) {
			art.detail(art.line([(x - size / 2, y), (x + size / 2, y)]), stroke: 0.6)
		}
		func button(_ x: Double, _ y: Double, _ name: String, diameter: Double, narrowness: Double = 1) {
			art.detail(art.circle(x, y, diameter: diameter), fill: 0.14, stroke: 0.42)
			symbol(name, x, y, size: diameter * 0.45, narrowness: narrowness)
		}
		func menu(_ x: Double, _ y: Double, diameter: Double, fill: Double) {
			art.detail(art.circle(x, y, diameter: diameter), fill: fill, stroke: 0.42)
			art.text("MENU", in: art.rect(x - diameter * 0.4, y - diameter * 0.11, diameter * 0.8, diameter * 0.22), opacity: 0.65)
		}
		func dots(_ x: Double, _ y: Double, radius: Double) {
			for (across, down) in [(0.0, -1.0), (1, 0), (0, 1), (-1, 0)] {
				art.dark(art.circle(x + across * radius, y + down * radius, diameter: 0.9), fill: 0.5)
			}
		}
		func volume(_ x: Double, _ y: Double, width: Double, length: Double) {
			art.detail(art.capsule(x, y, width, length), fill: 0.14, stroke: 0.42)
			plus(x, y - length / 2 + width / 2, size: width * 0.36)
			minus(x, y + length / 2 - width / 2, size: width * 0.36)
		}

		switch shape {
			case .whiteRemote:
				art.body(art.rounded(0, 0, width, length, radius: 3))
				// The infrared window across the top.
				art.dark(art.rounded(0.3, 0.3, width - 0.6, 3.2, radius: 1.5), fill: 0.6)
				art.detail(art.circle(middle, 21.2, diameter: 23), stroke: 0.42)
				art.detail(art.circle(middle, 21.2, diameter: 13.9), stroke: 0.42)
				symbol("playpause.fill", middle, 21.2, size: 5)
				plus(middle, 11.9, size: 2.6)
				minus(middle, 30.5, size: 2.6)
				symbol("backward.end.fill", middle - 9.2, 21.2, size: 3)
				symbol("forward.end.fill", middle + 9.2, 21.2, size: 3)
				menu(middle, 43.4, diameter: 10.6, fill: 0)
			case .aluminiumRemote:
				art.body(art.rounded(0, 0, width, length, radius: 3), fill: 0.1)
				art.detail(art.circle(middle, 25.2, diameter: 27), fill: 0.3, stroke: 0.42)
				art.body(art.circle(middle, 25.2, diameter: 12.6), fill: 0.1)
				dots(middle, 25.2, radius: 11.8)
				menu(middle - 7.7, 47.7, diameter: 11.7, fill: 0.3)
				button(middle + 7.7, 47.7, "playpause.fill", diameter: 11.7)
			case .firstSiriRemote:
				art.body(art.rounded(0, 0, width, length, radius: 7), fill: 0.16)
				// The touch surface ends where the gloss begins.
				art.screen(art.uneven(0.8, 0.8, width - 1.6, 53.7, topLeft: 6.2, bottomLeft: 0, bottomRight: 0, topRight: 6.2))
				art.dark(art.capsule(middle, 4, 3, 0.9), fill: 0.45)
				let near = middle - 8.4, far = middle + 8.4
				menu(near, 46.4, diameter: 13, fill: 0.14)
				button(far, 46.4, "tv", diameter: 13)
				button(near, 62.6, "mic", diameter: 13, narrowness: 0.7)
				button(near, 78.9, "playpause.fill", diameter: 13)
				volume(far, 70.8, width: 12.3, length: 29)
			case .siriRemote:
				// The Siri button on the right side.
				art.bump(.trailing, at: width, from: 26, half: 5)
				art.body(art.rounded(0, 0, width, length, radius: 5))
				art.dark(art.capsule(middle, 6.5, 2.2, 0.9), fill: 0.45)
				button(width - 6.9, 6.5, "power", diameter: 6.2)
				art.detail(art.circle(middle, 28, diameter: 31), fill: 0.3, stroke: 0.42)
				art.detail(art.circle(middle, 28, diameter: 17.8), stroke: 0.42)
				dots(middle, 28, radius: 13.6)
				let near = middle - 7.6, far = middle + 7.6
				button(near, 51.4, "chevron.left", diameter: 12.3)
				button(far, 51.4, "tv", diameter: 12.3)
				button(near, 66, "playpause", diameter: 12.3)
				button(near, 81, "speaker.slash", diameter: 12.3)
				volume(far, 73.6, width: 12, length: 26.7)
			default: break
		}
		return art
	}

	static func remoteSide(_ shape: AccessoryShape, depth: Double, length: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: depth, height: length, scale: scale)
		switch shape {
			case .firstSiriRemote:
				art.body(art.rounded(0, 0, depth, length, radius: 2.5), fill: 0.1)
				// The glass front over the aluminium back.
				art.detail(art.line([(1.3, 0.8), (1.3, length - 0.8)]), stroke: 0.42)
			case .siriRemote:
				art.body(art.uneven(0, 0, depth, length, topLeft: 2, bottomLeft: 2, bottomRight: depth * 0.6, topRight: depth * 0.6))
				art.detail(art.capsule(depth * 0.4, 26, 3, 10), fill: 0.14, stroke: 0.42)
			default:
				art.body(art.rounded(0, 0, depth, length, radius: 3))
		}
		return art
	}

	// MARK: Displays

	/// From the front, with the stand it comes on. Pro Display XDR's sizes are without one.
	static func displayFront(_ shape: AccessoryShape, width: Double, height: Double, inches: Double?, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: width, height: height, scale: scale)
		let middle = width / 2
		func lit(_ x: Double, _ y: Double, _ across: Double, _ down: Double) {
			let path = Path(art.rect(x, y, across, down))
			art.screen(path)
			art.display(path, inches: inches)
		}
		// A neck that flares into a foot.
		func stand(from top: Double, neck: Double, foot: Double) {
			art.body(art.rounded(middle - neck / 2, top - 4, neck, height - top + 4 - 6, radius: 1), fill: 0.1)
			art.body(art.polygon([(middle - neck / 2, height - 22), (middle + neck / 2, height - 22), (middle + foot / 2, height - 5), (middle + foot / 2, height), (middle - foot / 2, height), (middle - foot / 2, height - 5)]), fill: 0.14)
		}

		switch shape {
			case let .cinemaDisplay(shape):
				let panel = height * shape.panel, side = width * shape.side, chin = height * 0.053
				stand(from: panel, neck: width * shape.neck, foot: width * shape.foot)
				art.body(art.rounded(0, 0, width, panel, radius: 4), fill: 0.14)
				lit(side, height * 0.05, width - side * 2, panel - height * 0.05 - chin)
				appleLogo(&art, middle: middle, y: panel - chin / 2, width: chin * 0.5, opacity: 0.55)
			case let .ledDisplay(shape):
				let panel = height * shape.panel, side = width * shape.side, chin = height * 0.067
				stand(from: panel, neck: width * shape.neck, foot: width * shape.foot)
				art.body(art.rounded(0, 0, width, panel, radius: 14), fill: 0.24)
				lit(side, height * 0.048, width - side * 2, panel - height * 0.048 - chin)
				art.dark(art.circle(middle, height * 0.024, diameter: 5), fill: 0.5)
				appleLogo(&art, middle: middle, y: panel - chin / 2, width: chin * 0.5, opacity: 0.6)
			case let .studioDisplay(isXDR):
				// The same enclosure on both. What's left of the height is the stand.
				let panel = width * 0.5825, bezel = width * 0.02, plate = width * 0.24
				art.body(art.rounded(middle - plate / 2, panel - 4, plate, height - panel + 4 - 5, radius: 2), fill: 0.1)
				for x in [middle - plate / 2, middle + plate / 2 - 14] {
					art.body(art.rounded(x, height - 7, 14, 7, radius: 1.5), fill: 0.14)
				}
				// The hole for the cable, half hidden behind the display.
				art.detail(isXDR ? art.capsule(middle, panel + 10, 40, 64) : art.circle(middle, panel + 6, diameter: 36), stroke: 0.42)
				art.body(art.rounded(0, 0, width, panel, radius: 7), fill: 0.2)
				lit(bezel, bezel, width - bezel * 2, panel - bezel * 2)
				art.dark(art.circle(middle, bezel / 2, diameter: 4), fill: 0.5)
			case .proDisplay:
				art.body(art.rounded(0, 0, width, height, radius: 5), fill: 0.2)
				lit(8, 8, width - 16, height - 16)
			default: break
		}
		return art
	}

	static func displaySide(_ shape: AccessoryShape, depth: Double, height: Double, width: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: depth, height: height, scale: scale)
		if case .proDisplay = shape {
			art.body(art.rounded(0, 0, depth, height, radius: 3), fill: 0.12)
			return art
		}
		let panel: Double, thickness: Double, lean: Double
		switch shape {
			case let .cinemaDisplay(shape): (panel, thickness, lean) = (height * shape.panel, 45, 4)
			case let .ledDisplay(shape): (panel, thickness, lean) = (height * shape.panel, 38, 5)
			default: (panel, thickness, lean) = (width * 0.5825, 31, 0)
		}
		// The foot, then the leg leaning forward to the back of the display.
		let hinge = panel * 0.6
		art.body(art.polygon([(depth * 0.4, hinge), (depth * 0.54, hinge), (depth * 0.9, height - 8), (depth * 0.74, height - 8)]), fill: 0.12)
		art.body(art.rounded(0, height - 9, depth, 9, radius: 3), fill: 0.12)
		art.body(art.circle(depth * 0.47, hinge, diameter: 20), fill: 0.12)
		let x = depth * 0.24
		art.body(art.turned(art.rounded(x, 0, thickness, panel, radius: 5), about: (x + thickness / 2, panel / 2), degrees: lean))
		return art
	}
}
