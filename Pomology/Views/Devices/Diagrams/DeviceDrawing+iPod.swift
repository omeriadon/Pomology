import SwiftUI

/// Line drawings of iPod.
extension DeviceDrawing {
	/// The front of an iPod: enclosure, display and the controls of its line.
	static func iPodFront(_ device: Device, width: Double, height: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: width, height: height, scale: scale)
		art.body(art.rounded(0, 0, width, height, radius: iPodCorner(device, width: width)))
		switch device.line {
			case "touch":
				iPodTouchFront(&art, device: device, width: width, height: height)
			case "shuffle":
				iPodShuffleFront(&art, device: device, width: width, height: height)
			default:
				switch device.id {
					case "ipod-nano-6th-generation":
						iPodScreen(&art, device: device, middle: width / 2, centre: height / 2, aspect: (1, 1))
					case "ipod-nano-7th-generation":
						iPodScreen(&art, device: device, middle: width / 2, centre: height * 0.43, aspect: (240, 432))
						iPodHomeButton(&art, x: width / 2, y: height - 7, diameter: 9)
					default:
						iPodWheelFront(&art, device: device, width: width, height: height)
				}
		}
		return art
	}

	/// From the right: only the enclosure.
	static func iPodSide(_ device: Device, height: Double, depth: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: depth, height: height, scale: scale)
		let isRound = device.line == "touch" || device.line == "mini"
		art.body(art.rounded(0, 0, depth, height, radius: isRound ? depth * 0.45 : 1.2))
		return art
	}

	private static func iPodCorner(_ device: Device, width: Double) -> Double {
		switch device.line {
			case "touch": width * 0.14
			case "mini": width * 0.12
			case "shuffle": width * 0.16
			default: width * 0.09
		}
	}

	/// A display centred on a point, sized from its diagonal and the shape of its pixels.
	private static func iPodScreen(_ art: inout DiagramArt, device: Device, middle: Double, centre: Double, aspect: (Double, Double)) {
		guard let inches = device.screenNumber("screenSize") else { return }
		let diagonal = inches * 25.4
		let across = diagonal * aspect.0 / hypot(aspect.0, aspect.1)
		let down = diagonal * aspect.1 / hypot(aspect.0, aspect.1)
		let lit = art.rounded(middle - across / 2, centre - down / 2, across, down, radius: 0.8)
		art.screen(lit)
		art.display(lit, inches: inches)
	}

	private static func iPodHomeButton(_ art: inout DiagramArt, x: Double, y: Double, diameter: Double) {
		art.detail(art.circle(x, y, diameter: diameter), fill: 0.1, stroke: 0.42)
		let side = diameter * 0.32
		art.detail(art.rounded(x - side / 2, y - side / 2, side, side, radius: side * 0.28), stroke: 0.42)
	}

	private static func iPodTouchFront(_ art: inout DiagramArt, device: Device, width: Double, height: Double) {
		let isTall = height > 115
		iPodScreen(&art, device: device, middle: width / 2, centre: height / 2, aspect: isTall ? (640, 1136) : (2, 3))
		let screenHeight = (device.screenNumber("screenSize") ?? 3.5) * 25.4 * (isTall ? 0.871 : 0.832)
		let margin = (height - screenHeight) / 2
		iPodHomeButton(&art, x: width / 2, y: height - margin / 2, diameter: min(11, margin * 0.7))
		// The fourth generation was the first with a front camera.
		if !["ipod-touch-1st-generation", "ipod-touch-2nd-generation", "ipod-touch-3rd-generation"].contains(device.id) {
			art.dark(art.circle(width / 2, margin / 2, diameter: 2.6))
		}
	}

	/// A display above a click wheel.
	private static func iPodWheelFront(_ art: inout DiagramArt, device: Device, width: Double, height: Double) {
		let aspect: (Double, Double) = switch device.id {
			case "ipod-mini-1st-generation", "ipod-mini-2nd-generation": (138, 110)
			case "ipod-nano-4th-generation": (240, 320)
			case "ipod-nano-5th-generation": (240, 376)
			default: (4, 3)
		}
		let isTallScreen = aspect.1 > aspect.0
		let screenCentre = height * (isTallScreen ? 0.31 : 0.25)
		iPodScreen(&art, device: device, middle: width / 2, centre: screenCentre, aspect: aspect)
		let wheel = min(width * 0.76, height * (isTallScreen ? 0.34 : 0.42))
		let middle = height * (isTallScreen ? 0.79 : 0.72)
		art.detail(art.circle(width / 2, middle, diameter: wheel), fill: 0.1, stroke: 0.42)
		art.detail(art.circle(width / 2, middle, diameter: wheel * 0.38), stroke: 0.42)
	}

	private static func iPodShuffleFront(_ art: inout DiagramArt, device: Device, width: Double, height: Double) {
		switch device.id {
			case "ipod-shuffle-3rd-generation":
				// Its controls are on the headphones, so the front is only the clip.
				art.detail(art.rounded(width * 0.12, height * 0.16, width * 0.76, height * 0.78, radius: width * 0.1), fill: 0.04, stroke: 0.3)
			case "ipod-shuffle-1st-generation":
				let wheel = width * 0.82
				art.detail(art.circle(width / 2, height * 0.34, diameter: wheel), fill: 0.1, stroke: 0.42)
				art.detail(art.circle(width / 2, height * 0.34, diameter: wheel * 0.4), stroke: 0.42)
			default:
				let wheel = height * 0.82
				art.detail(art.circle(width / 2, height / 2, diameter: wheel), fill: 0.1, stroke: 0.42)
				art.detail(art.circle(width / 2, height / 2, diameter: wheel * 0.4), stroke: 0.42)
		}
	}
}
