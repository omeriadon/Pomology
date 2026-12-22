import Foundation

/// Where a device's buttons sit, seen from the front. Positions are millimetres from Apple's accessory drawings; the ones Apple has no drawing for are measured from its product photos.
struct DeviceControl {
	enum Kind {
		case ringSwitch, action, volume, side, top, cameraControl

		/// The button's name in the catalogue.
		var names: Set<String> {
			switch self {
				case .ringSwitch: ["Ring/Silent Switch", "Side Switch"]
				case .action: ["Action Button"]
				case .volume: ["Volume Buttons"]
				case .side: ["Side Button"]
				case .top: ["Top Button"]
				case .cameraControl: ["Camera Control"]
			}
		}
	}

	let kind: Kind
	let edge: DiagramArt.Edge
	/// From the top for a side edge, or from the left for the top edge.
	let centre: Double
	let half: Double
	/// Camera Control sits level with the edge rather than standing out.
	var isFlush: Bool { kind == .cameraControl }

	/// Every button the catalogue lists for the device, in place.
	static func all(for device: Device, width: Double, height: Double) -> [DeviceControl] {
		let listed = Set(device.specs["buttons"]?.value.strings ?? [])
		let placed = device.category == "ipad" ? iPad(device, width: width) : iPhone(device, width: width, height: height)
		return placed.filter { !$0.kind.names.isDisjoint(with: listed) }
	}

	private static func left(_ first: Kind, _ firstCentre: Double, _ firstHalf: Double, volume: (Double, Double), half: Double) -> [DeviceControl] {
		[
			DeviceControl(kind: first, edge: .leading, centre: firstCentre, half: firstHalf),
			DeviceControl(kind: .volume, edge: .leading, centre: volume.0, half: half),
			DeviceControl(kind: .volume, edge: .leading, centre: volume.1, half: half),
		]
	}

	private static func side(_ centre: Double, _ half: Double) -> DeviceControl {
		DeviceControl(kind: .side, edge: .trailing, centre: centre, half: half)
	}

	private static func camera(_ centre: Double) -> DeviceControl {
		DeviceControl(kind: .cameraControl, edge: .trailing, centre: centre, half: 8.55)
	}

	private static func iPhone(_ device: Device, width: Double, height: Double) -> [DeviceControl] {
		let top = DeviceControl(kind: .top, edge: .top, centre: width - 15.6, half: 5)
		switch device.id {
			case "iphone-1st-generation", "iphone-3g", "iphone-3gs":
				return left(.ringSwitch, 13.9, 2.6, volume: (23.9, 36.8), half: 3.4) + [top]
			case "iphone-4", "iphone-4s":
				return left(.ringSwitch, 12.6, 2.5, volume: (24.2, 34.3), half: 2.3) + [top]
			case "iphone-5", "iphone-5c", "iphone-5s", "iphone-se-1st-generation":
				return left(.ringSwitch, 19.5, 2.9, volume: (30.8, 40.9), half: 2.5) + [top]
			case "iphone-6", "iphone-6s", "iphone-7", "iphone-8", "iphone-se-2nd-generation", "iphone-se-3rd-generation":
				return left(.ringSwitch, 17.56, 2.9, volume: (34.56, 47.17), half: 5.31) + [side(34.64, 5.31)]
			case "iphone-6-plus", "iphone-6s-plus", "iphone-7-plus", "iphone-8-plus":
				return left(.ringSwitch, 18.5, 2.9, volume: (35.5, 48.1), half: 5.31) + [side(35.6, 5.1)]
			case "iphone-x", "iphone-xs", "iphone-xs-max":
				return left(.ringSwitch, 22, 2.4, volume: (34.8, 47.4), half: 4.9) + [side(40.6, 8.2)]
			case "iphone-xr", "iphone-11", "iphone-11-pro", "iphone-11-pro-max":
				return left(.ringSwitch, 24.6, 2.4, volume: (37.8, 51), half: 5.1) + [side(44.4, 8.4)]
			case "iphone-12", "iphone-12-pro":
				return left(.ringSwitch, 25.99, 2.85, volume: (39.31, 53.31), half: 5.65) + [side(46.31, 8.9)]
			case "iphone-12-mini", "iphone-13-mini":
				return left(.ringSwitch, 23.37, 2.85, volume: (36.68, 50.68), half: 5.65) + [side(43.68, 8.9)]
			case "iphone-12-pro-max":
				return left(.ringSwitch, 33.34, 2.85, volume: (46.65, 60.65), half: 5.65) + [side(53.65, 8.9)]
			case "iphone-13", "iphone-13-pro", "iphone-13-pro-max":
				return left(.ringSwitch, 32.22, 2.9, volume: (45.53, 59.53), half: 5.82) + [side(52.53, 9.07)]
			case "iphone-14", "iphone-14-plus":
				return left(.ringSwitch, 31.98, 2.96, volume: (45.43, 59.63), half: 5.92) + [side(52.53, 9.17)]
			case "iphone-14-pro", "iphone-14-pro-max":
				return left(.ringSwitch, 31.14, 2.96, volume: (44.59, 58.79), half: 5.92) + [side(55.54, 9.17)]
			case "iphone-15":
				return left(.ringSwitch, 32.83, 2.96, volume: (46.27, 60.47), half: 5.6) + [side(53.37, 8.85)]
			case "iphone-15-plus":
				return left(.ringSwitch, 31.94, 2.96, volume: (45.39, 59.59), half: 5.6) + [side(52.49, 8.85)]
			case "iphone-15-pro", "iphone-15-pro-max":
				return left(.action, 31.67, 3.02, volume: (45.22, 59.42), half: 5.6) + [side(56.17, 8.85)]
			case "iphone-16e", "iphone-17e":
				return left(.action, 31.28, 3.77, volume: (45.43, 59.63), half: 5.92) + [side(52.53, 9.17)]
			case "iphone-17-pro", "iphone-18-pro":
				return left(.action, 34.28, 3.45, volume: (48.43, 62.63), half: 5.6) + [side(55.53, 8.85), camera(98.4)]
			case "iphone-17-pro-max", "iphone-18-pro-max":
				return left(.action, 34.28, 3.45, volume: (48.43, 62.63), half: 5.6) + [side(55.53, 8.85), camera(111.82)]
			case "iphone-duo":
				// Closed, with the hinge on the left. The volume buttons are on the top edge.
				return [
					DeviceControl(kind: .volume, edge: .top, centre: 44.35, half: 5.44),
					DeviceControl(kind: .volume, edge: .top, centre: 57.73, half: 5.44),
					side(42.87, 9.34), camera(84.97),
				]
			default:
				// iPhone 16 family, iPhone 17 and iPhone Air share everything but the height of Camera Control.
				let control: Double = switch device.id {
					case "iphone-16": 96.23
					case "iphone-16-plus": 109.48
					case "iphone-16-pro": 98.19
					case "iphone-16-pro-max": 111.62
					case "iphone-17": 98.2
					case "iphone-air": 104.77
					default: height * 0.655
				}
				return left(.action, 34.08, 3.45, volume: (48.23, 62.43), half: 5.6) + [side(55.33, 8.85), camera(control)]
		}
	}

	private static func iPad(_ device: Device, width: Double) -> [DeviceControl] {
		func right(_ kind: Kind, _ centre: Double, _ half: Double) -> DeviceControl {
			DeviceControl(kind: kind, edge: .trailing, centre: centre, half: half)
		}
		func top(from distance: Double, length: Double) -> DeviceControl {
			DeviceControl(kind: .top, edge: .top, centre: width - distance - length / 2, half: length / 2)
		}
		let hasHome = device.specs["buttons"]?.value.strings.contains("Home Button") == true
		if hasHome {
			let hasSwitch = device.specs["buttons"]?.value.strings.contains("Side Switch") == true
			return [top(from: 9.37, length: 10)] + (hasSwitch
				? [right(.ringSwitch, 21.5, 2.6), right(.volume, 34, 5), right(.volume, 45.5, 5)]
				: [right(.volume, 26.25, 5), right(.volume, 39.68, 5)])
		}
		switch device.id {
			case "ipad-mini-a20-pro":
				return [
					DeviceControl(kind: .volume, edge: .top, centre: 14.44, half: 4.98),
					DeviceControl(kind: .volume, edge: .top, centre: 26.5, half: 4.98),
					top(from: 14.45, length: 18.67),
				]
			case "ipad-mini-6th-generation", "ipad-mini-a17-pro":
				return [
					DeviceControl(kind: .volume, edge: .top, centre: 17.85, half: 5.03),
					DeviceControl(kind: .volume, edge: .top, centre: 29.91, half: 5.03),
					top(from: 12.69, length: 17.12),
				]
			case "ipad-10th-generation", "ipad-a16":
				return [top(from: 15.15, length: 17.12), right(.volume, 27.75, 5.03), right(.volume, 39.81, 5.03)]
			default:
				return [top(from: 12.72, length: 12.06), right(.volume, 24.52, 5.03), right(.volume, 36.58, 5.03)]
		}
	}
}
