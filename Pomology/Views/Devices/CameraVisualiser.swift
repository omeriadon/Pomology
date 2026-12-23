import SwiftUI

/// A device's cameras on a drawing of its back, with everything else in the camera labelled, and where its front cameras are.
struct DeviceCameraVisualiser: View {
	let device: Device

	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			if !device.rearCameras.isEmpty, let width = DeviceDrawing.cameraWidth(device), let layout = CameraLayout(device, within: width) {
				DiagramPanel { zoom in
					rear(layout, width: width, zoom: zoom)
				}
			}
			if !device.frontCameras.isEmpty {
				FrontCameraCard(device: device, cameras: device.frontCameras)
			}
		}
	}

	@ViewBuilder private func rear(_ layout: CameraLayout, width: Double, zoom: CGFloat) -> some View {
		let isPad = device.category == "ipad"
		let scale = (isPad ? 2.2 : 108 / width) * zoom
		if let art = DeviceDrawing.cameraBack(device, layout: layout, scale: scale) {
			CalloutDiagram(
				art: art, callouts: layout.items.compactMap { callout(for: $0, scale: scale) }, showsDiagonal: false,
				fade: DiagramFade(trailing: isPad), gap: 22
			)
		}
	}

	private func callout(for item: CameraLayout.Item, scale: CGFloat) -> DiagramCallout? {
		let title: String
		let symbols: [HardwareSymbol]
		switch item.kind {
			case .mainCamera, .ultraWideCamera, .telephotoCamera:
				guard let lens = item.kind.lens(in: device.rearCameras) else { return nil }
				title = device.cameraLabel(for: lens)
				let symbol: HardwareSymbol = switch item.kind {
					case .ultraWideCamera: .system("field.of.view.ultrawide")
					case .telephotoCamera: .custom("field.of.view.telephoto")
					default: .system("field.of.view.wide")
				}
				symbols = item.kind == .ultraWideCamera && device.supportsMacroPhotography ? [symbol, .system("camera.macro")] : [symbol]
			case .flash: (title, symbols) = (item.label ?? "Flash", [.system("bolt.fill")])
			case .microphone: (title, symbols) = ("Microphone", [.system("mic.fill")])
			case .lidar: (title, symbols) = ("LiDAR Scanner", [.system("cube.transparent")])
			case .ambientLight: (title, symbols) = ("Ambient Light Sensor", [.system("sun.max")])
			default: return nil
		}
		let radius = max(item.width * scale / 2, 1) + 1
		let tall = max(item.height * scale / 2, 1) + 1
		let centre = CGPoint(x: item.x * scale, y: item.y * scale)
		let point = switch item.exit {
			case .left: CGPoint(x: centre.x - radius, y: centre.y)
			case .right: CGPoint(x: centre.x + radius, y: centre.y)
			case .topLeft, .topRight: CGPoint(x: centre.x, y: centre.y - tall)
		}
		return DiagramCallout(
			id: "\(item.id)", title: title, symbols: symbols, points: [point],
			side: item.exit == .left || item.exit == .topLeft ? .left : .right,
			exit: item.exit == .topLeft || item.exit == .topRight ? .up : .sideways
		)
	}
}

private extension SpecGroup {
	/// Wide unless its field of view says otherwise, because few cameras have a published figure.
	var isUltraWide: Bool { (specs["fieldOfView"]?.value.number ?? 0) >= 100 }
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
							Image(systemName: camera.isUltraWide ? "field.of.view.ultrawide" : "field.of.view.wide")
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
		if let whole = DeviceDrawing.frontCamera(device, camera: camera, scale: 1),
		   let (art, middle) = DeviceDrawing.frontCamera(device, camera: camera, scale: scale(whole.art.size.width))
		{
			// Where only the middle fits, both sides fade out.
			let isCropped = art.size.width > width + 1
			let start = isCropped ? min(max(middle - width / 2, 0), art.size.width - width) : 0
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
}
