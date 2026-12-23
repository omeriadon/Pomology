import SwiftUI

/// Line drawings of the camera on the back of iPhone and iPad.
extension DeviceDrawing {
	/// How much of the back's width is drawn: all of an iPhone's, or an iPad's corner.
	static func cameraWidth(_ device: Device) -> Double? {
		let width = device.number("widthClosed") ?? device.number("width")
		return device.category == "ipad" ? width.map { min($0, 50) } : width
	}

	/// The top of the back of a device.
	static func cameraBack(_ device: Device, layout: CameraLayout, scale: CGFloat) -> DiagramArt? {
		let isDuo = device.line == "duo", isPad = device.category == "ipad"
		guard let width = device.number("widthClosed") ?? device.number("width"), let shown = cameraWidth(device) else { return nil }
		let depth = layout.bottom + (isPad ? 20 : 26)
		var art = DiagramArt(width: shown, height: depth, scale: scale)

		// The buttons swap sides when the device is turned over.
		for control in DeviceControl.all(for: device, state: .closed) where !control.isFlush {
			switch control.edge {
				case .leading where !isPad && control.centre + control.half < depth: art.bump(.trailing, at: width, from: control.centre, half: control.half)
				case .trailing where control.centre + control.half < depth: art.bump(.leading, at: 0, from: control.centre, half: control.half)
				case .top where width - control.centre + control.half < shown: art.bump(.top, at: 0, from: width - control.centre, half: control.half)
				default: break
			}
		}

		// Longer and, on an iPad, wider than what's shown, so the far edges fall outside it and fade away.
		if isDuo {
			art.body(art.uneven(0, 0, width, depth + 40, topLeft: 13, bottomLeft: 0, bottomRight: 0, topRight: 3.2))
		} else {
			art.body(art.cornered(0, 0, isPad ? shown + 40 : width, depth + 40, profile: DeviceOutline(device)?.profile, radius: width * (isPad ? 0.065 : 0.17)))
		}
		for plateau in layout.plateaus {
			// Fully round ends are plain half circles, so they stay the same distance from a lens all the way round.
			let isPill = plateau.radius >= min(plateau.width, plateau.height) / 2 - 0.05
			let shape = isPill
				? art.capsule(plateau.x + plateau.width / 2, plateau.y + plateau.height / 2, plateau.width, plateau.height)
				: art.rounded(plateau.x, plateau.y, plateau.width, plateau.height, radius: plateau.radius)
			art.body(shape, fill: plateau.isDark ? 0.22 : 0.05)
		}
		for item in layout.items { draw(item, on: &art) }
		art.crop(to: CGSize(width: art.size.width, height: art.size.height), trailing: isPad)
		return art
	}

	/// One lens on its own, just as it is on the back.
	static func lens(_ item: CameraLayout.Item, scale: CGFloat) -> DiagramArt {
		var art = DiagramArt(width: item.width, height: item.height, scale: scale)
		draw(CameraLayout.Item(id: item.id, kind: item.kind, x: item.width / 2, y: item.height / 2, width: item.width, height: item.height, label: nil), on: &art)
		return art
	}

	private static func draw(_ item: CameraLayout.Item, on art: inout DiagramArt) {
		let x = item.x, y = item.y
		let least = item.kind == .microphone ? 2 / art.scale : 0
		let width = max(item.width, least), height = max(item.height, item.width == item.height ? least : 0)
		let shape = art.capsule(x, y, width, height)
		switch item.kind {
			case .mainCamera, .ultraWideCamera, .telephotoCamera:
				// The ring, the glass and the lens.
				art.body(shape, fill: 0.07)
				art.detail(art.circle(x, y, diameter: width * 0.72), fill: 0.1, stroke: 0.26)
				art.dark(art.circle(x, y, diameter: width * 0.34), fill: 0.3)
			case .microphone:
				art.dark(shape, fill: 0.55)
			case .lidar:
				art.detail(shape, fill: 0.34, stroke: 0.42)
			case .ambientLight:
				art.detail(shape, fill: 0.2, stroke: 0.42)
			default:
				art.detail(shape, fill: 0.04, stroke: 0.42)
				if width == height { art.detail(art.circle(x, y, diameter: width * 0.55), fill: 0.08, stroke: 0.22) }
		}
	}

	/// The top of a device's front, around its front camera, with how far along the camera is. An iPad with its camera on the long edge is turned to put it on top.
	static func frontCamera(_ device: Device, camera: SpecGroup, scale: CGFloat) -> (art: DiagramArt, camera: CGFloat)? {
		let state: LayoutPart.State = camera.id == "front-outer" ? .closed : .open
		guard let art = front(of: device, scale: scale, state: state, showsButtons: false) else { return nil }
		guard let spot = device.part(.frontCamera, on: .front, state: state)?.centre else { return (art, art.size.width / 2) }
		let fromRight = art.size.width / scale - spot.x
		return fromRight < spot.y ? (art.turnedLeft(), spot.y * scale) : (art, spot.x * scale)
	}
}
