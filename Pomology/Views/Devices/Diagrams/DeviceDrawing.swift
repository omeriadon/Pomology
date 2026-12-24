import SwiftUI

/// Line drawings of iPhone, iPad, Apple Watch and Apple HomeView.
enum DeviceDrawing {
	// MARK: iPhone and iPad

	/// The front of a phone or tablet: enclosure, buttons, display with its notch or Dynamic Island, and Home button. A folding iPhone is drawn open or closed.
	static func front(of device: Device, scale: CGFloat, state: LayoutPart.State = .open, showsButtons: Bool = true) -> DiagramArt? {
		guard let outline = DeviceOutline(device) else { return nil }
		let isClosed = state == .closed && device.number("widthClosed") != nil
		let width = isClosed ? device.number("widthClosed") ?? outline.width : outline.width
		let height = isClosed ? device.number("heightClosed") ?? outline.height : outline.height
		var art = DiagramArt(width: width, height: height, scale: scale)
		let controls = showsButtons ? DeviceControl.all(for: device, state: state) : []
		for control in controls where !control.isFlush {
			art.bump(control.edge, at: control.edge == .trailing ? width : 0, from: control.centre, half: control.half)
		}
		if isClosed {
			// The hinge is on the left.
			art.body(art.uneven(0, 0, width, height, topLeft: 3.2, bottomLeft: 3.2, bottomRight: 13, topRight: 13))
			art.detail(art.line([(2.6, 1.2), (2.6, height - 1.2)]))
		} else {
			// Apple gives no corner for the earliest iPads, so they get one that matches their photos.
			art.body(art.cornered(0, 0, width, height, profile: outline.profile, radius: width * 0.065))
		}
		for control in controls where control.isFlush {
			art.dark(art.capsule(width - 0.5, control.centre, max(1, 1.6 / scale), control.half * 2), fill: 0.45)
		}
		if isClosed {
			if let screen = device.part(.display, on: .front, state: state), let centre = screen.centre, let across = screen.width, let down = screen.height {
				let radius = screen.radius ?? 0
				let lit = art.uneven(centre.x - across / 2, centre.y - down / 2, across, down, topLeft: 1.6, bottomLeft: 1.6, bottomRight: radius, topRight: radius)
				art.screen(lit)
				var clear = lit
				if let camera = device.part(.frontCamera, on: .front, state: state), let middle = camera.centre, let size = camera.width {
					// The diagonal stops short of the camera in the corner.
					clear = clear.subtracting(art.circle(middle.x, middle.y, diameter: size + 3))
				}
				art.display(clear, inches: device.screens.first { $0.id == "outer" }?.specs["screenSize"]?.value.number)
			}
		} else if let screen = outline.screen {
			let whole = art.cornered(screen.x, screen.y, screen.width, screen.height, profile: screen.profile, radius: screen.cornerRadius)
			var lit = whole
			for part in device.parts(.notch, on: .front) {
				guard let centre = part.centre, let across = part.width, let down = part.height else { continue }
				lit = lit.subtracting(notch(art, middle: centre.x, top: centre.y - down / 2, width: across, depth: down, radius: part.radius ?? 0))
			}
			art.screen(lit)
			art.display(whole, inches: device.screenNumber("screenSize"))
		}
		frontParts(&art, device: device, state: state)
		return art
	}

	private static func frontParts(_ art: inout DiagramArt, device: Device, state: LayoutPart.State) {
		// Open, the camera is behind the display, so only its outline shows.
		let isHidden = state == .open && device.screens.first?.specs["cutout"]?.value.string == "Under Display"
		for part in device.parts(on: .front, state: state) {
			guard let centre = part.centre, let width = part.width, let height = part.height else { continue }
			let shape = art.capsule(centre.x, centre.y, width, height)
			switch part.kind {
				case .dynamicIsland: art.dark(shape, fill: 0.4)
				case .earpiece: art.dark(shape, fill: 0.26)
				case .frontCamera where isHidden: art.detail(shape, stroke: 0.3)
				case .frontCamera: art.dark(shape, fill: 0.34)
				case .home:
					art.detail(shape, fill: 0.1, stroke: 0.42)
					// Touch ID replaced the rounded square with a metal ring.
					if device.specs["biometrics"]?.value.string == "Touch ID" {
						art.detail(art.circle(centre.x, centre.y, diameter: width * 0.82), stroke: 0.22)
					} else {
						let side = width * 0.32
						art.detail(art.rounded(centre.x - side / 2, centre.y - side / 2, side, side, radius: side * 0.28), stroke: 0.42)
					}
				default: break
			}
		}
	}

	private static func notch(_ art: DiagramArt, middle: Double, top: Double, width: Double, depth: Double, radius: Double) -> Path {
		let flare = 0.9
		let left = middle - width / 2, right = middle + width / 2, bottom = top + depth
		return Path { path in
			path.move(to: art.point(left - flare, top - 1))
			path.addLine(to: art.point(left - flare, top))
			path.addQuadCurve(to: art.point(left, top + flare), control: art.point(left, top))
			path.addLine(to: art.point(left, bottom - radius))
			path.addQuadCurve(to: art.point(left + radius, bottom), control: art.point(left, bottom))
			path.addLine(to: art.point(right - radius, bottom))
			path.addQuadCurve(to: art.point(right, bottom - radius), control: art.point(right, bottom))
			path.addLine(to: art.point(right, top + flare))
			path.addQuadCurve(to: art.point(right + flare, top), control: art.point(right, top))
			path.addLine(to: art.point(right + flare, top - 1))
			path.closeSubpath()
		}
	}

	// MARK: Side views

	/// A phone or tablet from its right edge, with the display facing left and the camera standing out on the right.
	static func side(of device: Device, height: Double, depth: Double, scale: CGFloat, state: LayoutPart.State = .open) -> DiagramArt {
		var art = DiagramArt(width: depth, height: height, scale: scale)
		// The lenses stand out past the plateau, so they go behind it.
		let raised = device.parts(on: .back, state: .closed).filter { $0.rise != nil }
		for isPlateau in [false, true] {
			var bumps = Path()
			for part in raised where (part.kind == .plateau) == isPlateau && (isPlateau || part.kind?.isLens == true) {
				guard let y = part.y, let tall = part.height, let rise = part.rise else { continue }
				bumps = bumps.union(art.rounded(depth / 2, y - tall / 2, depth / 2 + rise, tall, radius: isPlateau ? 1.2 : 0.7))
			}
			if !bumps.isEmpty { art.body(bumps) }
		}
		// Closed, a folding iPhone is two halves, and the buttons are on the back one.
		let isClosed = state == .closed
		let half = isClosed ? depth / 2 : depth
		if isClosed {
			for x in [0, half] { art.body(art.rounded(x, 0, half, height, radius: 1.6)) }
		} else {
			art.body(sideOutline(art, of: device, depth: depth, height: height))
		}
		for control in DeviceControl.all(for: device, state: state) where control.edge == .trailing {
			art.detail(art.capsule(depth - half / 2, control.centre, max(half * 0.36, 2.4 / scale), control.half * 2), fill: 0.12, stroke: 0.42)
		}
		return art
	}

	/// The edge's own shape: rounded, flat, or flat glass over a curved back.
	private static func sideOutline(_ art: DiagramArt, of device: Device, depth: Double, height: Double) -> Path {
		let year = device.year ?? 0
		if device.category == "ipad" {
			if device.specs["buttons"]?.value.strings.contains("Home Button") == true {
				return art.uneven(0, 0, depth, height, topLeft: 1, bottomLeft: 1, bottomRight: depth * 0.78, topRight: depth * 0.78)
			}
			return art.rounded(0, 0, depth, height, radius: 1.5)
		}
		switch device.id {
			case "iphone-1st-generation", "iphone-3g", "iphone-3gs", "iphone-5c":
				return art.uneven(0, 0, depth, height, topLeft: 1.6, bottomLeft: 1.6, bottomRight: depth * 0.72, topRight: depth * 0.72)
			case "iphone-4", "iphone-4s", "iphone-5", "iphone-5s", "iphone-se-1st-generation":
				return art.rounded(0, 0, depth, height, radius: 0.8)
			default:
				let isRound = year < 2020 || device.line == "se"
				return art.rounded(0, 0, depth, height, radius: isRound ? depth / 2 : (year >= 2023 ? 2 : 1.2))
		}
	}

	// MARK: Apple Watch

	static func watchFront(_ device: Device, scale: CGFloat) -> DiagramArt? {
		watchCase(device, showsScreen: true, scale: scale)
	}

	/// The case from behind, with the dome its health sensors sit under. The dome's circle is in the drawing's points.
	static func watchBack(_ device: Device, scale: CGFloat) -> (art: DiagramArt, dome: CGRect)? {
		guard let dome = device.part(.sensorDome, on: .back), let centre = dome.centre, let size = dome.width,
		      var art = watchCase(device, showsScreen: false, scale: scale)?.mirrored() else { return nil }
		// Flipped with the case, so it stays in the middle of one with a crown guard.
		let x = art.size.width / scale - centre.x
		art.detail(art.circle(x, centre.y, diameter: size), fill: 0.08, stroke: 0.42)
		art.detail(art.circle(x, centre.y, diameter: size * 0.88), stroke: 0.16)
		return (art, art.rect(x - size / 2, centre.y - size / 2, size, size))
	}

	private static func watchCase(_ device: Device, showsScreen: Bool, scale: CGFloat) -> DiagramArt? {
		guard let outline = DeviceOutline(device) else { return nil }
		let width = outline.width, height = outline.height
		// Ultra's width includes its crown guard, so its case is listed on its own.
		let body = device.part(.watchCase, on: .front)?.width ?? width
		var art = DiagramArt(width: width, height: height, scale: scale)
		let crownGuard = device.part(.crownGuard, on: .right)
		// The guard and the crown share the space past the case.
		let wall = crownGuard == nil ? body : body + (width - body) * 0.65
		if let crown = device.part(.crown, on: .right), let y = crown.y, let length = crown.height {
			let end = crownGuard == nil ? body + max(2.27, 3 / scale) : max(width, wall + 2 / scale)
			art.body(art.rounded(body - 2, y - length / 2, end - body + 2, length, radius: 0.9), fill: 0.16)
			for step in -2 ... 2 {
				let line = y + Double(step) * length * 0.17
				art.detail(art.line([(max(wall, body) + 0.4 / scale, line), (end - 0.5, line)]), stroke: 0.3)
			}
		}
		if let button = device.part(.side, on: .right), let y = button.y, let length = button.height {
			art.bump(.trailing, at: wall, from: y, half: length / 2, rise: 1.8)
		}
		if let action = device.part(.action, on: .left), let y = action.y, let length = action.height {
			art.bump(.leading, at: 0, from: y, half: length / 2, rise: 2)
		}
		if let crownGuard, let y = crownGuard.y, let length = crownGuard.height {
			let top = y - length / 2, bottom = y + length / 2
			art.body(Path { path in
				path.move(to: art.point(body - 3, top))
				path.addCurve(to: art.point(wall, top + 3.4), control1: art.point(body, top + 0.6), control2: art.point(wall, top + 1.4))
				path.addLine(to: art.point(wall, bottom - 3.4))
				path.addCurve(to: art.point(body - 3, bottom), control1: art.point(wall, bottom - 1.4), control2: art.point(body, bottom - 0.6))
				path.closeSubpath()
			})
		}
		art.body(art.cornered(0, 0, body, height, profile: outline.profile, radius: body * 0.28))
		if showsScreen, let screen = outline.screen {
			let lit = art.cornered((body - screen.width) / 2, screen.y, screen.width, screen.height, profile: screen.profile, radius: screen.cornerRadius)
			art.screen(lit)
			art.display(lit, inches: hypot(screen.width, screen.height) / 25.4)
		}
		return art
	}

	/// From the right: glass on the left, the crown and side button on the edge, and the sensors' dome on the back.
	static func watchSide(_ device: Device, height: Double, depth: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: depth, height: height, scale: scale)
		if let dome = device.part(.sensorDome, on: .back), let y = dome.y, let size = dome.height, let rise = dome.rise {
			let half = size / 2
			art.body(Path { path in
				path.move(to: art.point(depth - 1, y - half))
				path.addLine(to: art.point(depth, y - half))
				path.addCurve(
					to: art.point(depth, y + half),
					control1: art.point(depth + rise * 1.36, y - half * 0.55), control2: art.point(depth + rise * 1.36, y + half * 0.55)
				)
				path.addLine(to: art.point(depth - 1, y + half))
				path.closeSubpath()
			}, fill: 0.12)
		}
		if device.line == "ultra" {
			// A flat rim around the glass, then walls that swell out and draw in again at the back.
			let inset = 1.6
			art.body(Path { path in
				path.move(to: art.point(0, inset + 0.8))
				path.addQuadCurve(to: art.point(0.8, inset), control: art.point(0, inset))
				path.addCurve(to: art.point(6.6, 0), control1: art.point(2.6, inset), control2: art.point(4, 0))
				path.addCurve(to: art.point(depth, 5), control1: art.point(9.6, 0), control2: art.point(depth, 1.6))
				path.addLine(to: art.point(depth, height - 5))
				path.addCurve(to: art.point(6.6, height), control1: art.point(depth, height - 1.6), control2: art.point(9.6, height))
				path.addCurve(to: art.point(0.8, height - inset), control1: art.point(4, height), control2: art.point(2.6, height - inset))
				path.addQuadCurve(to: art.point(0, height - inset - 0.8), control: art.point(0, height - inset))
				path.closeSubpath()
			})
		} else {
			art.body(art.rounded(0, 0, depth, height, radius: depth * 0.47))
			art.detail(art.line([(depth * 0.14, height * 0.09), (depth * 0.14, height * 0.91)]), stroke: 0.18)
		}
		if let crown = device.part(.crown, on: .right), let y = crown.y, let size = crown.height {
			art.detail(art.circle(depth * 0.5, y, diameter: size), fill: 0.12, stroke: 0.42)
			art.detail(art.circle(depth * 0.5, y, diameter: size * 0.72), stroke: 0.2)
		}
		if let button = device.part(.side, on: .right), let y = button.y, let length = button.height {
			art.detail(art.capsule(depth * 0.5, y, 3.6, length), fill: 0.12, stroke: 0.42)
		}
		return art
	}

	// MARK: Apple HomeView

	/// Apple's 3D model of HomeView on its stand, which is one of the positions the display tilts to.
	static let homeViewStand = (height: 173.2, depth: 108.6, displayThickness: 9.8)

	static func homeViewFront(_ device: Device, scale: CGFloat) -> DiagramArt? {
		guard let outline = DeviceOutline(device), let screen = outline.screen else { return nil }
		let isWall = device.line == "wall-mount"
		let width = outline.width
		// Leaning back, the display looks a little shorter than it is wide.
		let tall = isWall ? outline.height : 139.5
		var art = DiagramArt(width: width, height: isWall ? tall : homeViewStand.height, scale: scale)
		if !isWall {
			let base = (width - 84) / 2
			art.body(art.uneven(base, 100, 84, 73.2, topLeft: 0, bottomLeft: 6, bottomRight: 6, topRight: 0))
			for row in 0 ..< 4 {
				let y = 149 + Double(row) * 5
				art.detail(Path { path in
					path.move(to: art.point(base + 3, y))
					path.addLine(to: art.point(base + 81, y))
				}.strokedPath(StrokeStyle(lineWidth: 1, lineCap: .round, dash: [0.01, 3])), fill: 0.22, stroke: 0)
			}
		}
		let squash = tall / outline.height
		art.body(art.cornered(0, 0, width, tall, profile: outline.profile, radius: 24))
		let profile = screen.profile?.map { CGPoint(x: $0.x, y: $0.y * squash) }
		let lit = art.cornered(screen.x, screen.y * squash, screen.width, screen.height * squash, profile: profile, radius: screen.cornerRadius)
		art.screen(lit)
		if let camera = device.part(.frontCamera, on: .front), let centre = camera.centre, let size = camera.width {
			art.dark(art.circle(centre.x, centre.y * squash, diameter: size), fill: 0.3)
		}
		art.display(lit, inches: device.screenNumber("screenSize"))
		return art
	}

	/// The thin display leaning on its neck in front of the domed speaker. The display faces left.
	static func homeViewStandSide(scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: homeViewStand.depth, height: homeViewStand.height, scale: scale)
		let right = homeViewStand.depth, left = right - 84
		// The neck, from the dome to the back of the display.
		art.body(art.polygon([(left - 9, 100), (left - 4, 117), (left + 12, 113), (left + 7, 92)]), fill: 0.16)
		art.body(Path { path in
			path.move(to: art.point(left, 171))
			path.addLine(to: art.point(left, 123.8))
			path.addCurve(to: art.point(left + 42, 81.8), control1: art.point(left, 98), control2: art.point(left + 19, 81.8))
			path.addCurve(to: art.point(right, 123.8), control1: art.point(right - 19, 81.8), control2: art.point(right, 98))
			path.addLine(to: art.point(right, 171))
			path.addQuadCurve(to: art.point(right - 2.2, 173.2), control: art.point(right, 173.2))
			path.addLine(to: art.point(left + 2.2, 173.2))
			path.addQuadCurve(to: art.point(left, 171), control: art.point(left, 173.2))
			path.closeSubpath()
		})
		art.detail(art.line([(left, 146.5), (right, 146.5)]))
		for row in 0 ..< 4 {
			let y = 151 + Double(row) * 5
			art.detail(Path { path in
				path.move(to: art.point(left + 3, y))
				path.addLine(to: art.point(right - 3, y))
			}.strokedPath(StrokeStyle(lineWidth: 1, lineCap: .round, dash: [0.01, 3])), fill: 0.22, stroke: 0)
		}
		// 145.5 mm tall and 9.8 mm thick, leaning back.
		art.body(art.turned(art.rounded(24.3, -3.3, homeViewStand.displayThickness, 145.5, radius: 2.4), about: (29.2, 69.5), degrees: 19.6))
		return art
	}

	/// The wall-mounted model from behind, with its round mount.
	static func homeViewBack(_ device: Device, scale: CGFloat) -> DiagramArt {
		let width = device.number("width") ?? 145.5, height = device.number("height") ?? 145.5
		var art = DiagramArt(width: width, height: height, scale: scale)
		art.body(art.cornered(0, 0, width, height, profile: DeviceOutline(device)?.profile, radius: 24))
		art.detail(art.circle(width / 2, height / 2, diameter: 84), fill: 0.05, stroke: 0.42)
		appleLogo(&art, middle: width / 2, y: height * 0.45, width: 16, opacity: 0.32)
		if let port = device.part(.port, on: .back), let centre = port.centre, let across = port.width, let down = port.height {
			art.dark(art.capsule(centre.x, centre.y, across, down), fill: 0.5)
		}
		return art
	}

	/// The wall-mounted model from the side: only the display.
	static func homeViewWallSide(_: Device, height: Double, depth: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: depth, height: height, scale: scale)
		art.body(art.rounded(0, 0, depth, height, radius: 2.4))
		return art
	}
}
