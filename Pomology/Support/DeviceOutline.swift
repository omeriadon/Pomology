import Foundation

/// A device's outline in millimetres, from its catalogue size, with its screen when that can be worked out.
struct DeviceOutline: Hashable {
	struct Screen: Hashable {
		let width: Double
		let height: Double
	}

	let device: Device
	let width: Double
	let height: Double
	let screen: Screen?
	/// What's drawn: the front, or for a laptop or desktop Mac the footprint seen from above.
	let view: String

	/// The kinds of device with an outline.
	static let categories: [DeviceCategory] = [.iphone, .ipad, .mac, .watch]

	init?(_ device: Device) {
		guard Self.categories.contains(where: { $0.rawValue == device.category }),
		      let width = device.number("width"), let height = device.number("height"), width > 0, height > 0
		else { return nil }
		self.device = device
		// A Mac's height is how thick it is, so laptops and desktops are seen from above, by their depth. An all-in-one stands up.
		if device.category == "mac", device.specs["formFactor"]?.value.string != "All-in-One" {
			guard let depth = device.number("depth"), depth > 0 else { return nil }
			self.width = width
			self.height = depth
			screen = nil
			view = "Seen from above"
		} else {
			self.width = width
			self.height = height
			screen = Self.screen(of: device, width: width, height: height)
			view = "Front"
		}
	}

	/// The screen's size, from its diagonal (or area, on a watch) and the shape of its pixels. Drawn centred, as its exact place isn't in the catalogue.
	private static func screen(of device: Device, width: Double, height: Double) -> Screen? {
		let pixels = device.screens.first?.specs["resolution"]?.value.numbers ?? []
		guard pixels.count == 2, let long = pixels.max(), let short = pixels.min(), long > 0, short > 0 else { return nil }
		let ratio = short / long
		let longSide: Double
		if let diagonal = device.screenNumber("screenSize") {
			longSide = diagonal * 25.4 / (1 + ratio * ratio).squareRoot()
		} else if let area = device.screenNumber("displayArea") {
			longSide = (area / ratio).squareRoot()
		} else {
			return nil
		}
		let shortSide = longSide * ratio
		guard longSide < max(width, height), shortSide < min(width, height) else { return nil }
		return width < height ? Screen(width: shortSide, height: longSide) : Screen(width: longSide, height: shortSide)
	}
}
