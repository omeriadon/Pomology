import SwiftUI

/// Line drawings of iPhone, iPad, Apple Watch and Apple HomeView.
enum DeviceDrawing {
	// MARK: iPhone and iPad

	/// Which face of a folding iPhone to draw.
	enum Fold { case open, closed }

	/// The front of a phone or tablet: enclosure, buttons, display with its notch or Dynamic Island, and Home button.
	static func front(of device: Device, scale: CGFloat, fold: Fold = .open, showsButtons: Bool = true) -> DiagramArt? {
		if device.line == "duo", fold == .closed { return duoClosed(device, scale: scale) }
		guard let outline = DeviceOutline(device) else { return nil }
		let width = outline.width, height = outline.height
		var art = DiagramArt(width: width, height: height, scale: scale)
		if showsButtons {
			let controls = device.line == "duo" ? duoOpenControls : DeviceControl.all(for: device, width: width, height: height)
			for control in controls where !control.isFlush {
				art.bump(control.edge, at: control.edge == .trailing ? width : 0, from: control.centre, half: control.half)
			}
		}
		// Apple gives no corner for the earliest iPads, so they get one that matches their photos.
		art.body(art.cornered(0, 0, width, height, profile: outline.profile, radius: width * 0.065))
		if showsButtons {
			for control in DeviceControl.all(for: device, width: width, height: height) where control.isFlush && device.line != "duo" {
				art.dark(art.capsule(width - 0.5, control.centre, max(1, 1.6 / scale), control.half * 2), fill: 0.45)
			}
		}
		guard let screen = outline.screen else { return art }
		var lit = art.cornered(screen.x, screen.y, screen.width, screen.height, profile: screen.profile, radius: screen.cornerRadius)
		let middle = width / 2
		let cutout = device.screens.first?.specs["cutout"]?.value.string ?? ""
		switch cutout {
			case "Notch":
				lit = lit.subtracting(notch(art, middle: middle, top: screen.y, width: 34.83, depth: 5.3, radius: 3.8))
				art.screen(lit)
				art.dark(art.capsule(middle, screen.y + 1.6, 8.6, 1), fill: 0.26)
				art.dark(art.circle(middle + 8.6, screen.y + 1.8, diameter: 2.4), fill: 0.26)
			case "Smaller Notch":
				lit = lit.subtracting(notch(art, middle: middle, top: screen.y, width: 26.79, depth: device.line == "mini" ? 5.77 : 5.58, radius: 3.72))
				art.screen(lit)
				art.dark(art.circle(middle - 8.3, screen.y + 2.7, diameter: 2.6), fill: 0.26)
			case "Dynamic Island", "Smaller Dynamic Island":
				let small = cutout == "Smaller Dynamic Island"
				let islandWidth = small ? 15.67 : 20.7
				let centre = switch device.id {
					case "iphone-14-pro", "iphone-14-pro-max": 8.1
					case "iphone-15", "iphone-15-plus", "iphone-16", "iphone-16-plus": 8.18
					case "iphone-15-pro", "iphone-15-pro-max": 7.67
					case "iphone-16-pro", "iphone-16-pro-max": 7.71
					case "iphone-17": 7.79
					case "iphone-17-pro-max", "iphone-18-pro-max": 7.91
					case "iphone-air": 8.92
					default: 7.99
				}
				art.screen(lit)
				art.dark(art.capsule(middle, centre, islandWidth, 6.07), fill: 0.4)
				let end = islandWidth / 2 - 3.03
				art.dark(art.circle(device.line == "air" ? middle - end : middle + end, centre, diameter: 2.6), fill: 0.4)
			case "Under Display":
				art.screen(lit)
				art.detail(art.line([(middle, 0), (middle, height)]), stroke: 0.2)
				art.detail(art.circle(115.8, 10.5, diameter: 3), stroke: 0.3)
			default:
				art.screen(lit)
				let below = height - screen.y - screen.height
				if below > 12, device.category == "iphone" || cutout == "Home Button" {
					homeButton(&art, device: device, middle: middle, y: height - below / 2)
				}
				if device.category == "iphone" {
					earpiece(&art, device: device, middle: middle, top: screen.y)
				} else {
					iPadCamera(&art, device: device, width: width, height: height, top: screen.y)
				}
		}
		art.display(art.rect(screen.x, screen.y, screen.width, screen.height), inches: device.screenNumber("screenSize"))
		return art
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

	/// The Home button's diameter, seen from the front.
	static func homeDiameter(of device: Device) -> Double {
		device.category == "ipad" ? (device.line == "mini" ? 12.4 : 14.6) : 10.9
	}

	private static func homeButton(_ art: inout DiagramArt, device: Device, middle: Double, y: Double) {
		let diameter = homeDiameter(of: device)
		art.detail(art.circle(middle, y, diameter: diameter), fill: 0.1, stroke: 0.42)
		// Touch ID replaced the rounded square with a metal ring.
		let earlyHome: Set = [
			"iphone-1st-generation", "iphone-3g", "iphone-3gs", "iphone-4", "iphone-4s", "iphone-5", "iphone-5c",
			"ipad-1st-generation", "ipad-2", "ipad-3rd-generation", "ipad-4th-generation", "ipad-air", "ipad-mini", "ipad-mini-2",
		]
		if earlyHome.contains(device.id) {
			let side = diameter * 0.32
			art.detail(art.rounded(middle - side / 2, y - side / 2, side, side, radius: side * 0.28), stroke: 0.42)
		} else {
			art.detail(art.circle(middle, y, diameter: diameter * 0.82), stroke: 0.22)
		}
	}

	private static func earpiece(_ art: inout DiagramArt, device: Device, middle: Double, top: Double) {
		switch device.id {
			case "iphone-1st-generation", "iphone-3g", "iphone-3gs":
				art.dark(art.capsule(middle, 11.5, 10.6, 1.9), fill: 0.26)
			case "iphone-4", "iphone-4s":
				art.dark(art.capsule(middle, 9.9, 10.7, 2.2), fill: 0.26)
				art.dark(art.circle(18.6, 9.9, diameter: 2.6), fill: 0.26)
			case "iphone-5", "iphone-5c", "iphone-5s", "iphone-se-1st-generation":
				art.dark(art.capsule(middle, 10.4, 10, 1.7), fill: 0.26)
				art.dark(art.circle(middle, 5.4, diameter: 2.4), fill: 0.26)
			default:
				art.dark(art.capsule(middle, top * 0.53, 11.87, 1.4), fill: 0.26)
				art.dark(art.circle(middle - 10.6, top * 0.53, diameter: 2.4), fill: 0.26)
		}
	}

	private static func iPadCamera(_ art: inout DiagramArt, device: Device, width: Double, height: Double, top: Double) {
		guard !device.frontCameras.isEmpty else { return }
		if hasLandscapeCamera(device) {
			let mini = device.line == "mini"
			art.dark(art.circle(width - (mini ? 3.7 : 5), mini ? 84.92 : height / 2, diameter: 3), fill: 0.3)
		} else {
			art.dark(art.circle(width / 2, top * 0.5, diameter: 3), fill: 0.3)
		}
	}

	/// Whether an iPad's front camera is on its long edge.
	static func hasLandscapeCamera(_ device: Device) -> Bool {
		guard device.category == "ipad", let year = device.year else { return false }
		return switch device.line {
			case "pro", "air": year >= 2024
			case "mini": device.id == "ipad-mini-a20-pro"
			default: device.id == "ipad-10th-generation" || device.id == "ipad-a16"
		}
	}

	// MARK: iPhone Duo

	static let duoClosedSize = (width: 84.1, height: 117.8)

	/// Open, the half with the buttons is on the right.
	private static let duoOpenControls = [
		DeviceControl(kind: .volume, edge: .top, centre: 124.9, half: 5.44),
		DeviceControl(kind: .volume, edge: .top, centre: 138.3, half: 5.44),
		DeviceControl(kind: .side, edge: .trailing, centre: 42.87, half: 9.34),
	]

	private static func duoClosed(_ device: Device, scale: CGFloat) -> DiagramArt {
		let width = duoClosedSize.width, height = duoClosedSize.height
		var art = DiagramArt(width: width, height: height, scale: scale)
		for control in DeviceControl.all(for: device, width: width, height: height) where !control.isFlush {
			art.bump(control.edge, at: control.edge == .trailing ? width : 0, from: control.centre, half: control.half)
		}
		art.body(art.uneven(0, 0, width, height, topLeft: 3.2, bottomLeft: 3.2, bottomRight: 13, topRight: 13))
		art.dark(art.capsule(width - 0.5, 84.97, max(1, 1.6 / scale), 17.1), fill: 0.45)
		art.detail(art.line([(2.6, 1.2), (2.6, height - 1.2)]))
		let x = 4.13, y = (height - 112.28) / 2
		art.screen(art.uneven(x, y, 77.17, 112.28, topLeft: 1.6, bottomLeft: 1.6, bottomRight: 10.3, topRight: 10.3))
		art.dark(art.circle(73.39, 10.62, diameter: 6.07), fill: 0.4)
		let outer = device.screens.first { $0.id == "outer" }?.specs["screenSize"]?.value.number
		art.display(art.rect(x, y, 77.17, 112.28), inches: outer)
		return art
	}

	// MARK: Side views

	/// A phone or tablet from its right edge, with the display facing left and the camera standing out on the right.
	static func side(of device: Device, height: Double, depth: Double, scale: CGFloat, fold: Fold = .open) -> DiagramArt {
		var art = DiagramArt(width: depth, height: height, scale: scale)
		if device.line == "duo" {
			if fold == .closed {
				addCamera(to: &art, depth: depth, plateau: 4.7 ... 25.8, lenses: 7 ... 23.4, plateauRise: 3.64, lensRise: 5.72)
				for x in [0, depth / 2] { art.body(art.rounded(x, 0, depth / 2, height, radius: 1.6)) }
			} else {
				addCamera(to: &art, depth: depth, plateau: 4.7 ... 25.8, lenses: 7 ... 23.4, plateauRise: 3.64, lensRise: 5.72)
				art.body(art.rounded(0, 0, depth, height, radius: 1.6))
			}
			for centre in [42.87, 84.97] {
				art.detail(art.capsule(fold == .closed ? depth * 0.75 : depth / 2, centre, 2.6, 18), fill: 0.12, stroke: 0.42)
			}
			return art
		}
		if let layout = CameraLayout(device), let raised = layout.raised, let lenses = lensRange(layout) {
			let hasPlateau = !layout.plateaus.isEmpty
			let thin = device.category == "ipad" || (device.year ?? 0) < 2019
			let isFlat = (device.year ?? 0) < 2014 || (device.category == "ipad" && lensDiameter(layout) < 7.5)
			if !isFlat {
				addCamera(
					to: &art, depth: depth, plateau: hasPlateau ? raised : nil, lenses: lenses,
					plateauRise: thin ? 0.8 : 1.7, lensRise: hasPlateau ? (thin ? 1.3 : 3.2) : (thin ? 0.9 : 1.6)
				)
			}
		}
		art.body(sideOutline(art, of: device, depth: depth, height: height))
		let width = device.number("width") ?? 0
		for control in DeviceControl.all(for: device, width: width, height: height) where control.edge == .trailing {
			art.detail(art.capsule(depth / 2, control.centre, max(depth * 0.36, 2.4 / scale), control.half * 2), fill: 0.12, stroke: 0.42)
		}
		return art
	}

	private static func lensDiameter(_ layout: CameraLayout) -> Double {
		layout.items.filter(\.part.isLens).map(\.diameter).max() ?? 0
	}

	private static func lensRange(_ layout: CameraLayout) -> ClosedRange<Double>? {
		let lenses = layout.items.filter(\.part.isLens)
		guard let top = lenses.map({ $0.y - $0.diameter / 2 }).min(), let bottom = lenses.map({ $0.y + $0.diameter / 2 }).max() else { return nil }
		return top ... bottom
	}

	private static func addCamera(to art: inout DiagramArt, depth: Double, plateau: ClosedRange<Double>?, lenses: ClosedRange<Double>, plateauRise: Double, lensRise: Double) {
		let inside = depth / 2
		art.body(art.rounded(inside, lenses.lowerBound, depth - inside + lensRise, lenses.upperBound - lenses.lowerBound, radius: 0.7))
		if let plateau {
			art.body(art.rounded(inside, plateau.lowerBound, depth - inside + plateauRise, plateau.upperBound - plateau.lowerBound, radius: 1.2))
		}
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

	/// Offsets from the case's centre, scaled from Apple's drawing of the same generation.
	struct WatchControls {
		let crown: Double
		let crownHalf: Double
		let button: ClosedRange<Double>
		let domeHalf: Double
		let domeRise: Double

		init(_ device: Device, height: Double) {
			if device.line == "ultra" {
				self.init(crown: -6.44, crownHalf: 4.71, button: 1.71 ... 12.91, domeHalf: 13.65, domeRise: 2.44)
			} else if device.id.contains("series-10") || device.id.contains("series-11") || device.id.contains("series-12") {
				let large = height > 44
				self.init(crown: large ? -8.26 : -7.55, crownHalf: 3.5, button: large ? -0.41 ... 12.49 : -0.47 ... 11.42, domeHalf: large ? 13.3 : 12.35, domeRise: large ? 2.38 : 1.98)
			} else {
				let ratio = height / 45.08
				self.init(crown: -8.63 * ratio, crownHalf: 3.75 * ratio, button: 1.47 * ratio ... 12.47 * ratio, domeHalf: 13.1 * ratio, domeRise: 2.45)
			}
		}

		private init(crown: Double, crownHalf: Double, button: ClosedRange<Double>, domeHalf: Double, domeRise: Double) {
			self.crown = crown
			self.crownHalf = crownHalf
			self.button = button
			self.domeHalf = domeHalf
			self.domeRise = domeRise
		}
	}

	/// Apple gives Ultra's width with its crown guard, which stands out from the case itself.
	static func watchCaseWidth(_ device: Device, width: Double) -> Double {
		device.line == "ultra" ? width - 5.4 : width
	}

	static func watchFront(_ device: Device, scale: CGFloat) -> DiagramArt? {
		guard let outline = DeviceOutline(device) else { return nil }
		let width = outline.width, height = outline.height, centre = height / 2
		let isUltra = device.line == "ultra"
		let body = watchCaseWidth(device, width: width)
		let controls = WatchControls(device, height: height)
		var art = DiagramArt(width: width, height: height, scale: scale)
		if isUltra {
			// The crown, then its guard with the side button in it, then the Action button on the other side.
			art.body(art.rounded(body - 2, centre + controls.crown - controls.crownHalf, width - body + 2, controls.crownHalf * 2, radius: 1.2), fill: 0.16)
			crownRidges(&art, x: width - 1.5, y: centre + controls.crown, half: controls.crownHalf)
			art.bump(.trailing, at: body + 3, from: centre + 7.3, half: 5.6, rise: 1.6)
			art.body(Path { path in
				path.move(to: art.point(body - 4, centre - 17))
				path.addCurve(to: art.point(body + 3.2, centre - 12.4), control1: art.point(body + 0.4, centre - 16), control2: art.point(body + 1.4, centre - 13.7))
				path.addLine(to: art.point(body + 3.2, centre + 13))
				path.addCurve(to: art.point(body - 4, centre + 17.6), control1: art.point(body + 1.4, centre + 14.3), control2: art.point(body + 0.4, centre + 16.6))
				path.closeSubpath()
			})
			art.bump(.leading, at: 0, from: centre + 4.2, half: 7.2, rise: 2)
		} else {
			let stand = max(2.27, 3 / scale)
			art.body(art.rounded(body - 2, centre + controls.crown - controls.crownHalf, stand + 2, controls.crownHalf * 2, radius: 0.9), fill: 0.16)
			crownRidges(&art, x: body + stand * 0.55, y: centre + controls.crown, half: controls.crownHalf)
			art.bump(.trailing, at: body, from: centre + (controls.button.lowerBound + controls.button.upperBound) / 2, half: (controls.button.upperBound - controls.button.lowerBound) / 2, rise: 1.8)
		}
		art.body(art.cornered(0, 0, body, height, profile: outline.profile, radius: body * 0.28))
		if let screen = outline.screen {
			let x = (body - screen.width) / 2
			// The glass, with the display inside it.
			let rim = isUltra ? 1.5 : 0.9
			art.detail(art.cornered(rim, rim, body - rim * 2, height - rim * 2, profile: nil, radius: body * 0.27), stroke: 0.16)
			art.screen(art.cornered(x, screen.y, screen.width, screen.height, profile: screen.profile, radius: screen.cornerRadius))
			art.display(art.rect(x, screen.y, screen.width, screen.height), inches: hypot(screen.width, screen.height) / 25.4)
		}
		return art
	}

	private static func crownRidges(_ art: inout DiagramArt, x: Double, y: Double, half: Double) {
		for step in -2 ... 2 {
			let line = y + Double(step) * half * 0.34
			art.detail(art.line([(x - 0.5, line), (x + 0.9, line)]), stroke: 0.3)
		}
	}

	/// From the right: glass on the left, the crown and side button on the edge, the band's slots, and the sensors' dome on the back.
	static func watchSide(_ device: Device, height: Double, depth: Double, scale: CGFloat) -> DiagramArt {
		let controls = WatchControls(device, height: height)
		let centre = height / 2, isUltra = device.line == "ultra"
		var art = DiagramArt(width: depth, height: height, scale: scale)
		art.body(Path { path in
			path.move(to: art.point(depth - 1, centre - controls.domeHalf))
			path.addLine(to: art.point(depth, centre - controls.domeHalf))
			path.addCurve(
				to: art.point(depth, centre + controls.domeHalf),
				control1: art.point(depth + controls.domeRise * 1.36, centre - controls.domeHalf * 0.55),
				control2: art.point(depth + controls.domeRise * 1.36, centre + controls.domeHalf * 0.55)
			)
			path.addLine(to: art.point(depth - 1, centre + controls.domeHalf))
			path.closeSubpath()
		}, fill: 0.12)
		let shell = isUltra
			? art.uneven(0, 1.6, depth, height - 3.2, topLeft: 1.2, bottomLeft: 1.2, bottomRight: depth * 0.42, topRight: depth * 0.42).union(art.rounded(depth * 0.2, 0, depth * 0.62, height, radius: depth * 0.24))
			: art.rounded(0, 0, depth, height, radius: depth * 0.47)
		art.body(shell)
		// The slots the band slides into, one near each end.
		for end in [-1.0, 1] {
			art.detail(art.capsule(depth * (isUltra ? 0.54 : 0.6), centre + end * (centre - (isUltra ? 4.6 : 3.9)), depth * 0.5, 2.5, degrees: end * 24), fill: 0.2, stroke: 0.3)
		}
		art.detail(art.line([(depth * 0.14, height * 0.09), (depth * 0.14, height * 0.91)]), stroke: 0.18)
		art.detail(art.circle(depth * 0.5, centre + controls.crown, diameter: controls.crownHalf * 2), fill: 0.12, stroke: 0.42)
		art.detail(art.circle(depth * 0.5, centre + controls.crown, diameter: controls.crownHalf * 1.45), stroke: 0.2)
		art.detail(
			art.capsule(depth * 0.5, centre + (controls.button.lowerBound + controls.button.upperBound) / 2, 3.6, controls.button.upperBound - controls.button.lowerBound),
			fill: 0.12, stroke: 0.42
		)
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
		art.dark(art.circle(width / 2, screen.y * squash / 2, diameter: 3), fill: 0.3)
		art.display(lit.boundingRect, inches: device.screenNumber("screenSize"))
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

	/// How far down the back of the wall-mounted model its port is.
	static let homeViewBackPort = 0.62

	/// The wall-mounted model from behind, with its round mount.
	static func homeViewBack(_ device: Device, scale: CGFloat) -> DiagramArt {
		let width = device.number("width") ?? 145.5, height = device.number("height") ?? 145.5
		var art = DiagramArt(width: width, height: height, scale: scale)
		art.body(art.cornered(0, 0, width, height, profile: DeviceOutline(device)?.profile, radius: 24))
		art.detail(art.circle(width / 2, height / 2, diameter: 84), fill: 0.05, stroke: 0.42)
		appleLogo(&art, middle: width / 2, y: height * 0.45, width: 16, opacity: 0.32)
		art.dark(art.capsule(width / 2, height * homeViewBackPort, 9, 3.2), fill: 0.5)
		return art
	}

	/// The wall-mounted model from the side: only the display.
	static func homeViewWallSide(_: Device, height: Double, depth: Double, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: depth, height: height, scale: scale)
		art.body(art.rounded(0, 0, depth, height, radius: 2.4))
		return art
	}
}
