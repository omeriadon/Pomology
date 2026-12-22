import Foundation

/// A device's outline in millimetres, from its catalogue size, with its screen when that can be worked out.
struct DeviceOutline: Hashable {
	/// The screen's place and size, measured from the body's top left corner.
	struct Screen: Hashable {
		let x: Double
		let y: Double
		let width: Double
		let height: Double
		/// Used when there's no profile. Square when the catalogue doesn't know it.
		let cornerRadius: Double
		/// One corner's curve, measured from Apple's drawing, if there is one.
		let profile: [CGPoint]?
	}

	/// The gap from each edge of the body to the display's active area, where the catalogue knows it.
	struct Bezels: Hashable {
		let top: Double?
		let bottom: Double?
		let left: Double?
		let right: Double?

		var isEmpty: Bool { top == nil && bottom == nil && left == nil && right == nil }
	}

	let device: Device
	let width: Double
	let height: Double
	let screen: Screen?
	let bezels: Bezels
	/// One corner of the body, from Apple's drawing or 3D model, if there is one. Without it the corners are square.
	let profile: [CGPoint]?
	/// What's drawn: the front, or for a laptop or desktop Mac the footprint seen from above.
	let view: String
	/// What isn't known about this device, so the drawing says what it's falling back on.
	let notes: [String]

	/// The kinds of device with an outline.
	static let categories: [DeviceCategory] = [.iphone, .ipad, .mac, .watch, .homeview]

	init?(_ device: Device) {
		guard Self.categories.contains(where: { $0.rawValue == device.category }),
		      let width = device.number("width"), let fullHeight = device.number("height"), width > 0, fullHeight > 0
		else { return nil }
		// HomeView's display is square. On its stand it tilts back, so its height there is the stand's, not the display's.
		let height = device.category == "homeview" ? width : fullHeight
		self.device = device
		self.width = width
		let bodyProfile = Self.profile(device.specs["bodyCornerProfile"]?.value.numbers, width: width, height: device.category == "mac" ? 0 : height)
		var notes: [String] = []
		// A Mac's height is how thick it is, so laptops and desktops are seen from above, by their depth. An all-in-one stands up.
		if device.category == "mac", device.specs["formFactor"]?.value.string != "All-in-One" {
			guard let depth = device.number("depth"), depth > 0 else { return nil }
			self.height = depth
			screen = nil
			bezels = Bezels(top: nil, bottom: nil, left: nil, right: nil)
			view = "Seen from above"
			if bodyProfile == nil { notes.append("Body corners aren't known, so they're drawn square.") }
		} else {
			self.height = height
			view = "Front"
			let bezels = Bezels(
				top: device.screenNumber("bezelTop"), bottom: device.screenNumber("bezelBottom"),
				left: device.screenNumber("bezelLeft"), right: device.screenNumber("bezelRight")
			)
			self.bezels = bezels
			let screenRadius = device.screenNumber("screenCornerRadius")
			let screenProfileNumbers = device.screens.first?.specs["screenCornerProfile"]?.value.numbers
			let placed = Self.screen(of: device, width: width, height: height, bezels: bezels, radius: screenRadius ?? 0, profile: screenProfileNumbers)
			screen = placed.screen
			notes += placed.notes
			if bodyProfile == nil { notes.append("Body corners aren't known, so they're drawn square.") }
			if device.category == "mac" { notes.append("The outline is the full height, including the stand.") }
			if device.category == "homeview", height != fullHeight {
				notes.append("The outline is the display, seen straight on. The stand isn't drawn.")
			}
			if placed.screen != nil, placed.screen?.profile == nil, screenRadius == nil {
				notes.append("Screen corners aren't known, so they're drawn square.")
			}
		}
		profile = bodyProfile
		self.notes = notes
	}

	/// The screen's size and place. Where the catalogue has both bezels across an axis, they fix the screen's size and place on it. Otherwise its size comes from its diagonal (or pixel density or area, on a watch) and the shape of its pixels, drawn centred.
	private static func screen(of device: Device, width: Double, height: Double, bezels: Bezels, radius: Double, profile: [Double]?) -> (screen: Screen?, notes: [String]) {
		let calculated = calculatedSize(of: device, width: width, height: height)
		func axis(_ near: Double?, _ far: Double?, of length: Double, calculated: Double?) -> (offset: Double, length: Double, known: Bool)? {
			if let near, let far, near >= 0, far >= 0, near + far < length { return (near, length - near - far, true) }
			guard let calculated else { return nil }
			return ((length - calculated) / 2, calculated, false)
		}
		guard let across = axis(bezels.left, bezels.right, of: width, calculated: calculated.map(\.width)),
		      let down = axis(bezels.top, bezels.bottom, of: height, calculated: calculated.map(\.height))
		else {
			return (nil, ["Screen size isn't known, so it isn't drawn."])
		}
		var notes: [String] = []
		switch (across.known, down.known) {
			case (true, true): break
			case (false, false): notes.append("Screen position isn't known, so it's drawn centred.")
			case (false, true): notes.append("The side bezels aren't known, so the screen is centred from side to side.")
			case (true, false): notes.append("The top and bottom bezels aren't known, so the screen is centred from top to bottom.")
		}
		let corner = min(radius, min(across.length, down.length) / 2)
		let curve = Self.profile(profile, width: across.length, height: down.length)
		return (Screen(x: across.offset, y: down.offset, width: across.length, height: down.length, cornerRadius: corner, profile: curve), notes)
	}

	/// A corner profile as points, from the left edge to the top edge, kept to the corner's own half of each side. The catalogue's sizes are sometimes rounded a little under the drawing's, so a point that would run past the middle of a side is dropped; those points lie almost on the straight edge. Nil when there are fewer than two points left.
	private static func profile(_ numbers: [Double]?, width: Double, height: Double) -> [CGPoint]? {
		guard let numbers, numbers.count >= 4, numbers.count.isMultiple(of: 2) else { return nil }
		let points = stride(from: 0, to: numbers.count, by: 2).map { CGPoint(x: numbers[$0], y: numbers[$0 + 1]) }
		let kept = points.filter { $0.x <= width / 2 + 0.001 && (height == 0 || $0.y <= height / 2 + 0.001) }
		return kept.count >= 2 ? kept : nil
	}

	/// The screen's size from its diagonal (or pixel density or area, on a watch) and the shape of its pixels, when it fits inside the body.
	private static func calculatedSize(of device: Device, width: Double, height: Double) -> (width: Double, height: Double)? {
		let pixels = device.screens.first?.specs["resolution"]?.value.numbers ?? []
		guard pixels.count == 2, let long = pixels.max(), let short = pixels.min(), long > 0, short > 0 else { return nil }
		let ratio = short / long
		let longSide: Double
		if let diagonal = device.screenNumber("screenSize") {
			longSide = diagonal * 25.4 / (1 + ratio * ratio).squareRoot()
		} else if device.category == "watch", let density = device.screenNumber("pixelDensity"), density > 0 {
			// A watch's area leaves out its rounded corners, so its pixels give a truer size.
			longSide = long / density * 25.4
		} else if let area = device.screenNumber("displayArea") {
			longSide = (area / ratio).squareRoot()
		} else {
			return nil
		}
		let shortSide = longSide * ratio
		guard longSide < max(width, height), shortSide < min(width, height) else { return nil }
		return width < height ? (shortSide, longSide) : (longSide, shortSide)
	}
}
