import SwiftUI

/// Line drawings of the camera on the back of iPhone and iPad.
extension DeviceDrawing {
	/// The top of the back of a device: all of an iPhone's width, or an iPad's corner.
	static func cameraBack(_ device: Device, layout: CameraLayout, scale: CGFloat) -> DiagramArt? {
		let isDuo = device.line == "duo"
		guard let width = isDuo ? duoClosedSize.width : device.number("width") else { return nil }
		let lowest = max(layout.raised?.upperBound ?? 0, layout.items.map { $0.y + $0.diameter / 2 }.max() ?? 0)
		let isPad = device.category == "ipad"
		let shown = isPad ? min(width, 50) : width
		let depth = lowest + (isPad ? 20 : 26)
		var art = DiagramArt(width: shown, height: depth, scale: scale)
		let profile = DeviceOutline(device)?.profile

		// The buttons swap sides when the device is turned over.
		let height = isDuo ? duoClosedSize.height : device.number("height") ?? 150
		for control in DeviceControl.all(for: device, width: width, height: height) where !control.isFlush && control.centre + control.half < depth {
			switch control.edge {
				case .leading where !isPad: art.bump(.trailing, at: width, from: control.centre, half: control.half)
				case .trailing: art.bump(.leading, at: 0, from: control.centre, half: control.half)
				case .top where width - control.centre + control.half < shown: art.bump(.top, at: 0, from: width - control.centre, half: control.half)
				default: break
			}
		}

		// Longer and, on an iPad, wider than what's shown, so the far edges fall outside it and fade away.
		if isDuo {
			art.body(art.uneven(0, 0, width, depth + 40, topLeft: 13, bottomLeft: 0, bottomRight: 0, topRight: 3.2))
		} else {
			art.body(art.cornered(0, 0, isPad ? shown + 40 : width, depth + 40, profile: profile, radius: width * (isPad ? 0.065 : 0.17)))
		}
		for plateau in layout.plateaus {
			art.body(art.rounded(plateau.x, plateau.y, plateau.width, plateau.height, radius: plateau.radius), fill: plateau.isDark ? 0.22 : 0.05)
		}
		for item in layout.items { draw(item, on: &art) }
		art.crop(to: CGSize(width: art.size.width, height: art.size.height), trailing: isPad)
		return art
	}

	private static func draw(_ item: CameraLayout.Item, on art: inout DiagramArt) {
		let x = item.x, y = item.y, size = item.diameter
		switch item.part {
			case .main, .ultraWide, .telephoto:
				art.body(art.circle(x, y, diameter: size), fill: 0.09)
				art.detail(art.circle(x, y, diameter: size * 0.8), fill: 0.1, stroke: 0.24)
				art.detail(art.circle(x, y, diameter: size * 0.5), fill: 0.16, stroke: 0.2)
				art.dark(art.circle(x, y, diameter: size * 0.24), fill: 0.3)
				// A glint across the glass.
				let radius = size * 0.31
				art.detail(Path { path in
					path.addArc(center: art.point(x, y), radius: radius * art.scale, startAngle: .degrees(195), endAngle: .degrees(255), clockwise: false)
				}, stroke: 0.4)
			case .flash:
				let shape = item.height.map { art.capsule(x, y, size, $0) } ?? art.circle(x, y, diameter: size)
				art.detail(shape, fill: 0.04, stroke: 0.42)
				if item.height == nil { art.detail(art.circle(x, y, diameter: size * 0.55), fill: 0.08, stroke: 0.22) }
			case .microphone:
				let least = 2 / art.scale
				art.dark(item.height.map { art.capsule(x, y, max(size, least), $0) } ?? art.circle(x, y, diameter: max(size, least)), fill: 0.55)
			case .lidar:
				art.detail(art.circle(x, y, diameter: size), fill: 0.34, stroke: 0.42)
			case .ambientLight:
				art.detail(art.circle(x, y, diameter: size), fill: 0.2, stroke: 0.42)
		}
	}

	/// The top of a device's front, around its front camera.
	static func frontCamera(_ device: Device, camera: SpecGroup, scale: CGFloat) -> DiagramArt? {
		let isOuter = camera.id == "front-outer"
		guard var art = front(of: device, scale: scale, fold: isOuter ? .closed : .open, showsButtons: false) else { return nil }
		if hasLandscapeCamera(device) { art = art.turnedLeft() }
		return art
	}
}
