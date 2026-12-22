import Foundation

/// Where everything on the back of a device's camera sits, in millimetres from the top left corner, seen from behind.
/// Positions come from Apple's accessory drawings. The older devices Apple has no drawing for are measured from its product photos.
struct CameraLayout {
	enum Part: Hashable {
		case main, ultraWide, telephoto, flash, microphone, lidar, ambientLight

		var isLens: Bool { self == .main || self == .ultraWide || self == .telephoto }
	}

	/// How a label's line leaves the part.
	enum Exit { case left, right, topLeft, topRight }

	struct Item: Identifiable {
		let part: Part
		let x: Double
		let y: Double
		let diameter: Double
		var exit: Exit = .right
		/// Taller or wider than it is round, for iPhone 5s's flash and iPhone Duo's microphone.
		var height: Double?

		var id: Part { part }
	}

	/// The raised glass or metal around the lenses.
	struct Plateau {
		let x: Double
		let y: Double
		let width: Double
		let height: Double
		let radius: Double
		/// Solid glass, like iPhone X's, rather than part of the back.
		var isDark = false
	}

	let items: [Item]
	var plateaus: [Plateau] = []

	/// The top and bottom of the raised part, for the side view.
	var raised: ClosedRange<Double>? {
		let edges = plateaus.map { ($0.y, $0.y + $0.height) } + lensEdges
		guard let top = edges.map(\.0).min(), let bottom = edges.map(\.1).max() else { return nil }
		return top ... bottom
	}

	private var lensEdges: [(Double, Double)] {
		items.filter(\.part.isLens).map { ($0.y - $0.diameter / 2, $0.y + $0.diameter / 2) }
	}

	private static func lens(_ part: Part, _ x: Double, _ y: Double, _ diameter: Double, _ exit: Exit = .left) -> Item {
		Item(part: part, x: x, y: y, diameter: diameter, exit: exit)
	}

	private static func flash(_ x: Double, _ y: Double, _ diameter: Double, _ exit: Exit = .right, height: Double? = nil) -> Item {
		Item(part: .flash, x: x, y: y, diameter: diameter, exit: exit, height: height)
	}

	private static func mic(_ x: Double, _ y: Double, _ diameter: Double, _ exit: Exit = .right, height: Double? = nil) -> Item {
		Item(part: .microphone, x: x, y: y, diameter: diameter, exit: exit, height: height)
	}

	private static func lidar(_ x: Double, _ y: Double, _ diameter: Double, _ exit: Exit = .right) -> Item {
		Item(part: .lidar, x: x, y: y, diameter: diameter, exit: exit)
	}

	private static func plateau(_ x: ClosedRange<Double>, _ y: ClosedRange<Double>, _ radius: Double, isDark: Bool = false) -> Plateau {
		Plateau(x: x.lowerBound, y: y.lowerBound, width: x.upperBound - x.lowerBound, height: y.upperBound - y.lowerBound, radius: radius, isDark: isDark)
	}

	/// Three lenses in a square: two on the left, one on the right.
	private static func square(
		_ topLeft: Part, _ bottomLeft: Part, _ right: Part, left x: Double, _ top: Double, _ bottom: Double,
		right rightX: Double, _ middle: Double, lens size: Double, flash flashSpot: (Double, Double), microphone: (Double, Double), lidar lidarY: Double?,
		plateau: Plateau
	) -> CameraLayout {
		var items = [
			lens(topLeft, x, top, size), lens(bottomLeft, x, bottom, size), lens(right, rightX, middle, size, .right),
			flash(rightX, flashSpot.0, flashSpot.1), mic(microphone.0, microphone.1, 1.15),
		]
		if let lidarY { items.append(lidar(rightX, lidarY, 5.4)) }
		return CameraLayout(items: items, plateaus: [plateau])
	}

	/// The full-width plateau of the iPhone 17 Pro and 18 Pro.
	private static func wide(right: Double, telephoto: Double, lens size: Double, dot: Double, body: Double) -> CameraLayout {
		CameraLayout(
			items: [
				lens(.ultraWide, 14.37, 14.37, size), lens(.telephoto, telephoto, 23.99, size), lens(.main, 14.37, 33.61, size),
				flash(right, 13.82, dot), mic(right, 23.99, 1.15), lidar(right, 34.16, dot),
			],
			plateaus: [plateau(4.7 ... body - 4.7, 4.7 ... 43.3, 12.5)]
		)
	}

	init(items: [Item], plateaus: [Plateau] = []) {
		self.items = items
		self.plateaus = plateaus
	}

	init?(_ device: Device) {
		guard let layout = device.category == "ipad" ? Self.iPad(device) : Self.iPhone(device) else { return nil }
		self = layout
	}

	private static func iPhone(_ device: Device) -> CameraLayout? {
		switch device.id {
			case "iphone-1st-generation", "iphone-3g", "iphone-3gs":
				CameraLayout(items: [lens(.main, 10.4, 9.1, 5)])
			case "iphone-4", "iphone-4s":
				CameraLayout(items: [lens(.main, 8.4, 8.6, 6), flash(14.6, 8.6, 2.6)])
			case "iphone-5", "iphone-5c":
				CameraLayout(items: [lens(.main, 9.3, 7.2, 6), mic(14.9, 7.2, 1, .topRight), flash(18.5, 7.2, 3.6)])
			case "iphone-5s", "iphone-se-1st-generation":
				CameraLayout(items: [lens(.main, 9.2, 6.8, 6), mic(14.9, 6.8, 1, .topRight), flash(18.5, 6.8, 2.6, height: 4.6)])
			case "iphone-6", "iphone-6s", "iphone-6-plus", "iphone-6s-plus":
				CameraLayout(items: [lens(.main, 13.2, 7, 7), mic(18.9, 7, 1.2, .topRight), flash(23.2, 7, 3.75)])
			case "iphone-7", "iphone-8", "iphone-se-2nd-generation", "iphone-se-3rd-generation":
				CameraLayout(items: [lens(.main, 10.24, 10.24, 8.57), mic(18.13, 10.24, 1.5, .topRight), flash(22.84, 10.24, 3.75)])
			case "iphone-7-plus", "iphone-8-plus":
				CameraLayout(
					items: [lens(.main, 10.4, 10.35, 6.6), lens(.telephoto, 20.7, 10.35, 6.6, .topLeft), mic(28.45, 10.35, 1.2, .topRight), flash(33.1, 10.35, 3.75)],
					plateaus: [plateau(5.9 ... 25.2, 5.7 ... 15, 4.65, isDark: true)]
				)
			case "iphone-x", "iphone-xs", "iphone-xs-max":
				CameraLayout(
					items: [lens(.main, 11.6, 11.5, 6.8), flash(11.6, 18.3, 3.75), lens(.telephoto, 11.6, 24.9, 6.8)],
					plateaus: [plateau(6.2 ... 17, 6.2 ... 30.2, 5.4, isDark: true)]
				)
			case "iphone-xr":
				CameraLayout(items: [lens(.main, 11.9, 11.9, 11), mic(11.9, 20.9, 1.2), flash(11.9, 26, 3.75)])
			case "iphone-11":
				CameraLayout(
					items: [lens(.main, 12.3, 12.4, 11.3), lens(.ultraWide, 12.3, 26.7, 11.3), mic(23.9, 11.9, 2), flash(23.9, 19.5, 5.2)],
					plateaus: [plateau(4.6 ... 31.4, 4.9 ... 34, 8.4)]
				)
			case "iphone-11-pro", "iphone-11-pro-max":
				CameraLayout(
					items: [
						lens(.main, 12.1, 11.8, 12), lens(.telephoto, 12.1, 26.8, 12), lens(.ultraWide, 25.1, 19.4, 12, .right),
						flash(25.1, 9.2, 5.2), mic(25.1, 29.7, 1.8),
					],
					plateaus: [plateau(4.8 ... 32.2, 4.6 ... 34.3, 8.4)]
				)
			case "iphone-12":
				CameraLayout(
					items: [lens(.ultraWide, 12.73, 12.73, 12.1), lens(.main, 12.73, 27.01, 12.1), mic(25.28, 12.28, 2), flash(25.28, 19.87, 5.66)],
					plateaus: [plateau(3.43 ... 34.13, 3.43 ... 36.3, 9.3)]
				)
			case "iphone-12-mini":
				CameraLayout(
					items: [lens(.ultraWide, 10.67, 10.67, 12.1), lens(.main, 10.67, 24.95, 12.1), mic(22.21, 10.22, 2), flash(22.21, 17.81, 5.66)],
					plateaus: [plateau(1.67 ... 30.76, 1.67 ... 33.95, 9)]
				)
			case "iphone-12-pro":
				square(
					.main, .telephoto, .ultraWide, left: 12.16, 12.16, 27.58, right: 25.51, 19.87, lens: 12.45,
					flash: (9.17, 5.8), microphone: (30.23, 27.38), lidar: 30.5, plateau: plateau(2.12 ... 35.44, 2.12 ... 37.62, 9.6)
				)
			case "iphone-12-pro-max":
				square(
					.main, .telephoto, .ultraWide, left: 13.43, 13.43, 30.9, right: 28.56, 22.16, lens: 14.11,
					flash: (10.11, 5.8), microphone: (33.69, 30.89), lidar: 34.4, plateau: plateau(1.7 ... 40.18, 1.7 ... 42.63, 11)
				)
			case "iphone-13":
				CameraLayout(
					items: [lens(.ultraWide, 11.88, 11.88, 13.69), lens(.main, 24.24, 24.24, 13.69, .right), flash(26.11, 10.01, 6.28), mic(10.43, 25.69, 2, .left)],
					plateaus: [plateau(1.15 ... 35.12, 1.15 ... 35.12, 9.8)]
				)
			case "iphone-13-mini":
				CameraLayout(
					items: [lens(.ultraWide, 10.85, 10.85, 13.69), lens(.main, 23.21, 23.21, 13.69, .right), flash(25.1, 8.98, 6.28), mic(9.4, 24.66, 2, .left)],
					plateaus: [plateau(1 ... 33.07, 1 ... 32.97, 9.4)]
				)
			case "iphone-13-pro", "iphone-13-pro-max":
				square(
					.telephoto, .main, .ultraWide, left: 13.43, 13.43, 31.35, right: 30.08, 22.39, lens: 15.53,
					flash: (9.42, 6.28), microphone: (35.76, 32.21), lidar: 35.4, plateau: plateau(1.15 ... 42.39, 1.15 ... 43.62, 11.6)
				)
			case "iphone-14":
				CameraLayout(
					items: [lens(.ultraWide, 11.88, 11.88, 14.38), lens(.main, 24.63, 24.63, 14.38, .right), flash(26.3, 10.21, 6.28), mic(10.62, 25.89, 2, .left)],
					plateaus: [plateau(1.15 ... 35.9, 1.15 ... 35.9, 10)]
				)
			case "iphone-14-plus":
				CameraLayout(
					items: [lens(.ultraWide, 12.55, 12.55, 14.38), lens(.main, 25.3, 25.3, 14.38, .right), flash(26.97, 10.87, 6.28), mic(11.29, 26.56, 2, .left)],
					plateaus: [plateau(1.28 ... 36.57, 1.28 ... 36.57, 10.4)]
				)
			case "iphone-14-pro", "iphone-14-pro-max":
				square(
					.telephoto, .main, .ultraWide, left: 14.28, 14.28, 33.52, right: 32.12, 23.9, lens: 15.61,
					flash: (10.32, 6.9), microphone: (37.91, 33.98), lidar: 37.5, plateau: plateau(2.19 ... 44.12, 2.19 ... 45.61, 11.8)
				)
			case "iphone-15", "iphone-15-plus":
				CameraLayout(
					items: [lens(.ultraWide, 12.73, 12.73, 15.07), lens(.main, 25.64, 25.64, 15.07, .right), flash(27.32, 11.06, 6.28), mic(11.47, 26.9, 2, .left)],
					plateaus: [plateau(1.22 ... 37.15, 1.22 ... 37.15, 11)]
				)
			case "iphone-15-pro", "iphone-15-pro-max", "iphone-16-pro", "iphone-16-pro-max":
				square(
					.ultraWide, .main, .telephoto, left: 14.17, 14.17, 33.41, right: 32.16, 23.79, lens: 16.2,
					flash: (10.22, 6.92), microphone: (37.95, 34), lidar: 37.6, plateau: plateau(1.04 ... 45.22, 1.04 ... 46.54, 12.6)
				)
			case "iphone-16", "iphone-16-plus", "iphone-17":
				CameraLayout(
					items: [lens(.ultraWide, 13.62, 13.62, 16), mic(20.54, 22.48, 1, .left), lens(.main, 13.62, 31.34, 16), flash(device.id == "iphone-17" ? 30.41 : 30.01, 22.48, 6.28)],
					plateaus: [plateau(1.12 ... 26.12, 1.28 ... 43.68, 12.5)]
				)
			case "iphone-16e", "iphone-17e":
				CameraLayout(items: [lens(.main, 13.32, 13.32, 14.97), mic(24.3, 13.32, 1.3, .topRight), flash(29.68, 13.32, 3.75)])
			case "iphone-17-pro":
				wide(right: 58.03, telephoto: 32.36, lens: 16.2, dot: 6.7, body: 71.9)
			case "iphone-17-pro-max":
				wide(right: 64.16, telephoto: 32.36, lens: 16.2, dot: 6.7, body: 78)
			case "iphone-18-pro":
				wide(right: 58.03, telephoto: 32.49, lens: 16.58, dot: 6.9, body: 71.9)
			case "iphone-18-pro-max":
				wide(right: 64.16, telephoto: 32.49, lens: 16.58, dot: 6.9, body: 78)
			case "iphone-air":
				CameraLayout(
					items: [lens(.main, 16.29, 16.29, 15.82), mic(51.34, 16.29, 2, .topRight), flash(58.42, 16.29, 6.3)],
					plateaus: [plateau(4.7 ... 70, 4.7 ... 27.9, 11.6)]
				)
			case "iphone-duo":
				CameraLayout(
					items: [
						lens(.ultraWide, 15.25, 15.25, 16.2), lens(.main, 32.98, 15.25, 16.2, .topLeft),
						mic(49.58, 10.95, 3.32, height: 1.5), flash(49.58, 19.7, 3.75),
					],
					plateaus: [plateau(4.94 ... 60.56, 4.7 ... 25.8, 10.55)]
				)
			default:
				nil
		}
	}

	private static func iPad(_ device: Device) -> CameraLayout? {
		switch device.id {
			case "ipad-pro-11-inch-m4", "ipad-pro-11-inch-m5", "ipad-pro-13-inch-m4", "ipad-pro-13-inch-m5":
				CameraLayout(
					items: [
						lens(.main, 14.03, 14.03, 10.8), lidar(14.03, 26.05, 8.41, .left),
						Item(part: .ambientLight, x: 26.82, y: 11.93, diameter: 3.6), flash(26.82, 20.04, 6.7), mic(26.82, 27.98, 1.7),
					],
					plateaus: [plateau(4.3 ... 35.7, 4.3 ... 35.6, 9.6)]
				)
			case "ipad-pro-11-inch-2nd-generation", "ipad-pro-11-inch-3rd-generation", "ipad-pro-11-inch-4th-generation",
			     "ipad-pro-12-9-inch-4th-generation", "ipad-pro-12-9-inch-5th-generation", "ipad-pro-12-9-inch-6th-generation":
				CameraLayout(
					items: [
						lens(.ultraWide, 13.12, 13.12, 8.83), lens(.main, 13.12, 25.14, 8.83),
						flash(25.91, 11.03, 3.75), lidar(25.91, 19.13, 7.44), mic(25.91, 27.07, 1.5),
					],
					plateaus: [plateau(3.95 ... 34.31, 3.95 ... 34.31, 9)]
				)
			case "ipad-pro-11-inch", "ipad-pro-12-9-inch-3rd-generation":
				CameraLayout(items: [lens(.main, 13.1, 13.1, 10), mic(13.1, 22.6, 1.2), flash(13.1, 28.9, 4.2)])
			case "ipad-pro-10-5-inch", "ipad-pro-12-9-inch-2nd-generation":
				CameraLayout(items: [lens(.main, 10.2, 10.5, 8.5), flash(10.2, 19, 3.75)])
			case "ipad-pro-9-7-inch":
				CameraLayout(items: [lens(.main, 12, 11.7, 7.6), mic(18.7, 11.7, 1.1), flash(12, 20.1, 3.75)])
			case "ipad-pro-12-9-inch":
				CameraLayout(items: [lens(.main, 11.1, 11.5, 7), mic(17.8, 11.5, 1.1)])
			case "ipad-air-2":
				CameraLayout(items: [lens(.main, 12, 11.7, 7), mic(18.7, 11.7, 1.1)])
			case "ipad-mini-4":
				CameraLayout(items: [lens(.main, 11.1, 11.5, 6.5), mic(17.8, 11.5, 1.1)])
			case "ipad-air-3rd-generation":
				CameraLayout(items: [lens(.main, 10.2, 10.5, 6.5)])
			case "ipad-mini-5", "ipad-mini", "ipad-mini-2", "ipad-mini-3":
				CameraLayout(items: [lens(.main, 11.1, 11.5, 6)])
			case "ipad-10th-generation", "ipad-a16":
				CameraLayout(items: [lens(.main, 14.9, 14.9, 11.89), mic(14.9, 29.82, 1.6)])
			case "ipad-air-4th-generation", "ipad-air-5th-generation", "ipad-air-11-inch-m2", "ipad-air-11-inch-m3", "ipad-air-11-inch-m4",
			     "ipad-air-13-inch-m2", "ipad-air-13-inch-m3", "ipad-air-13-inch-m4":
				CameraLayout(items: [lens(.main, 12.69, 12.69, 11.89), mic(12.69, 27.62, 1.6)])
			case "ipad-mini-6th-generation", "ipad-mini-a17-pro":
				CameraLayout(items: [lens(.main, 12.8, 12.8, 11.89), mic(12.8, 22.6, 0.9), flash(12.8, 27.8, 3.75)])
			case "ipad-mini-a20-pro":
				CameraLayout(items: [lens(.main, 14.03, 14.02, 12.16), mic(14.03, 24.8, 1), flash(14.03, 32.11, 6.7)])
			case "ipad-1st-generation":
				nil
			default:
				CameraLayout(items: [lens(.main, 14.37, 11.66, 7)])
		}
	}
}

extension CameraLayout.Part {
	/// The catalogue's camera this lens is. iPads call their main camera "Wide" or "Rear".
	func lens(in cameras: [SpecGroup]) -> SpecGroup? {
		switch self {
			case .main: cameras.first { $0.id == "main" || $0.id == "wide" || $0.id == "rear" }
			case .ultraWide: cameras.first { $0.id == "ultra-wide" }
			case .telephoto: cameras.first { $0.id == "telephoto" }
			default: nil
		}
	}
}
