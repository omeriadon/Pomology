import SwiftUI

/// A device's cameras on a drawing of its back, with everything else in the camera labelled, and where its front cameras are.
struct DeviceCameraVisualiser: View {
	let device: Device

	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			if !device.rearCameras.isEmpty, let layout = CameraLayout(device) {
				DiagramPanel { zoom in
					rear(layout, zoom: zoom)
				}
			}
			if !device.frontCameras.isEmpty {
				FrontCameraCard(device: device, cameras: device.frontCameras)
			}
		}
	}

	@ViewBuilder private func rear(_ layout: CameraLayout, zoom: CGFloat) -> some View {
		let isPad = device.category == "ipad"
		let width = device.line == "duo" ? DeviceDrawing.duoClosedSize.width : device.number("width") ?? 71
		let scale = (isPad ? 2.2 : 108 / width) * zoom
		if let art = DeviceDrawing.cameraBack(device, layout: layout, scale: scale) {
			CalloutDiagram(
				art: art, callouts: layout.items.compactMap { callout(for: $0, in: layout, scale: scale) }, showsDiagonal: false,
				fade: DiagramFade(trailing: isPad), gap: 22
			)
		}
	}

	private func callout(for item: CameraLayout.Item, in _: CameraLayout, scale: CGFloat) -> DiagramCallout? {
		let title: String
		let symbols: [HardwareSymbol]
		switch item.part {
			case .main, .ultraWide, .telephoto:
				guard let lens = item.part.lens(in: device.rearCameras) else { return nil }
				title = device.cameraLabel(for: lens)
				let symbol: HardwareSymbol = switch item.part {
					case .ultraWide: .system("field.of.view.ultrawide")
					case .telephoto: .custom("field.of.view.telephoto")
					default: .system("field.of.view.wide")
				}
				symbols = item.part == .ultraWide && device.supportsMacroPhotography ? [symbol, .system("camera.macro")] : [symbol]
			case .flash: (title, symbols) = (flashName, [.system("bolt.fill")])
			case .microphone: (title, symbols) = ("Microphone", [.system("mic.fill")])
			case .lidar: (title, symbols) = ("LiDAR Scanner", [.system("cube.transparent")])
			case .ambientLight: (title, symbols) = ("Ambient Light Sensor", [.system("sun.max")])
		}
		let radius = max(item.diameter * scale / 2, 1) + 1
		let tall = max((item.height ?? item.diameter) * scale / 2, 1) + 1
		let centre = CGPoint(x: item.x * scale, y: item.y * scale)
		let point = switch item.exit {
			case .left: CGPoint(x: centre.x - radius, y: centre.y)
			case .right: CGPoint(x: centre.x + radius, y: centre.y)
			case .topLeft, .topRight: CGPoint(x: centre.x, y: centre.y - tall)
		}
		return DiagramCallout(
			id: "\(item.part)", title: title, symbols: symbols, points: [point],
			side: item.exit == .left || item.exit == .topLeft ? .left : .right,
			exit: item.exit == .topLeft || item.exit == .topRight ? .up : .sideways
		)
	}

	private var flashName: String {
		let year = device.year ?? 0
		if device.category == "ipad" {
			return device.line == "pro" && year >= 2024 ? "Adaptive True Tone Flash" : "True Tone Flash"
		}
		if ["iphone-4", "iphone-4s", "iphone-5", "iphone-5c"].contains(device.id) { return "LED Flash" }
		let isAdaptive = ["air", "duo"].contains(device.line) || (["pro", "pro-max"].contains(device.line) && year >= 2022)
		return isAdaptive ? "Adaptive True Tone Flash" : "True Tone Flash"
	}
}

private struct FrontCameraCard: View {
	let device: Device
	let cameras: [SpecGroup]

	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			ForEach(cameras) { camera in
				HStack(spacing: 16) {
					FrontCameraDrawing(device: device, camera: camera)
					VStack(alignment: .leading, spacing: 2) {
						Text(cameras.count > 1 ? camera.name : "Front Camera")
							.font(.caption)
							.foregroundStyle(.secondary)
						HStack(spacing: 5) {
							Image(systemName: "field.of.view.wide")
								.imageScale(.small)
								.foregroundStyle(.secondary)
							Text(device.cameraLabel(for: camera))
								.font(.subheadline.weight(.medium))
						}
					}
					Spacer(minLength: 0)
				}
			}
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 14)
		.background(.quaternary.opacity(0.45), in: .rect(cornerRadius: 18, style: .continuous))
	}
}

/// The top of the device's front, close enough to see the camera.
private struct FrontCameraDrawing: View {
	let device: Device
	let camera: SpecGroup

	private let width: CGFloat = 96
	private let height: CGFloat = 38

	var body: some View {
		if let whole = DeviceDrawing.frontCamera(device, camera: camera, scale: 1), let art = DeviceDrawing.frontCamera(device, camera: camera, scale: scale(whole.size.width)) {
			// Where only the middle fits, both sides fade out.
			let isCropped = art.size.width > width + 1
			let start = isCropped ? offset(art) : 0
			DiagramArtView(art: art, showsDiagonal: false)
				.offset(x: -start)
				.frame(width: width, height: height, alignment: .topLeading)
				.modifier(FadeModifier(fade: DiagramFade(leading: isCropped && start > 1, trailing: isCropped && start < art.size.width - width - 1)))
				.padding(.top, 2)
				.accessibilityHidden(true)
		}
	}

	private func scale(_ millimetres: CGFloat) -> CGFloat {
		millimetres > 95 ? 1.3 : width / millimetres
	}

	/// How much of the left is hidden, so the camera is in view.
	private func offset(_ art: DiagramArt) -> CGFloat {
		let camera = camera.id == "front-inner" ? 115.8 * art.scale : device.id == "ipad-mini-a20-pro" ? 84.92 * art.scale : art.size.width / 2
		return min(max(camera - width / 2, 0), art.size.width - width)
	}
}
