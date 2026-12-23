import SwiftUI

/// A device's cameras on a drawing of its back, with everything else in the camera labelled, and where its front cameras are. Each lens opens into its details.
struct DeviceCameraVisualiser: View {
	@Environment(\.catalogue) private var catalogue
	@SpecVisibilitySetting private var specVisibility
	let device: Device

	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			if !device.rearCameras.isEmpty, let width = DeviceDrawing.cameraWidth(device), let layout = CameraLayout(device, within: width) {
				DiagramPanel { zoom in
					rear(layout, width: width, zoom: zoom)
				}
			} else if !device.rearCameras.isEmpty {
				CameraRows(device: device, cameras: device.rearCameras, isFront: false)
			}
			if !device.frontCameras.isEmpty {
				CameraRows(device: device, cameras: device.frontCameras, isFront: true)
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
			) {
				ZStack {
					ForEach(layout.items) { item in
						if let lens = item.kind.lens(in: device.rearCameras) {
							let details = LensDetails(lens, of: device, in: catalogue, visibility: specVisibility)
							if !details.isEmpty {
								LensButton(details: details, diameter: item.width * scale)
									.position(x: item.x * scale, y: item.y * scale)
							}
						}
					}
				}
				.frame(width: art.size.width, height: art.size.height)
			}
		}
	}

	private func callout(for item: CameraLayout.Item, scale: CGFloat) -> DiagramCallout? {
		let title: String
		let symbols: [HardwareSymbol]
		switch item.kind {
			case .mainCamera, .ultraWideCamera, .telephotoCamera:
				guard let lens = item.kind.lens(in: device.rearCameras) else { return nil }
				title = device.cameraLabel(for: lens)
				let symbol = lens.lensSymbol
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
	var isUltraWide: Bool { id == "ultra-wide" || (specs["fieldOfView"]?.value.number ?? 0) >= 100 }

	var lensSymbol: HardwareSymbol {
		if id == "telephoto" { return .custom("field.of.view.telephoto") }
		return .system(isUltraWide ? "field.of.view.ultrawide" : "field.of.view.wide")
	}
}

private struct LensTitle: View {
	let device: Device
	let camera: SpecGroup

	var body: some View {
		HStack(spacing: 5) {
			Group {
				switch camera.lensSymbol {
					case let .system(name): Image(systemName: name)
					case let .custom(name): Image(name)
					case .systemPair: EmptyView()
				}
			}
			.imageScale(.small)
			.foregroundStyle(.secondary)
			.accessibilityHidden(true)
			Text(device.cameraLabel(for: camera))
				.font(.subheadline.weight(.medium))
		}
	}
}

private extension LensDetails {
	/// Anything unknown is left out, and the resolution is already in the title. Like the drawings, the rest shows in Simple too,
	/// unless it's been hidden one by one.
	init(_ camera: SpecGroup, of device: Device, in catalogue: Catalogue, visibility: SpecVisibility) {
		// Always metric, because focal lengths are never given in inches.
		let formatter = SpecFormatter(units: .metric, catalogue: catalogue)
		func facts(_ styles: [(key: String, symbol: String, tint: Color)]) -> [Fact] {
			styles.compactMap { style in
				guard let property = catalogue.properties.first(where: { $0.key == style.key }), !visibility.isExplicitlyHidden(property),
				      let spec = camera.specs[style.key], spec.value != .null
				else { return nil }
				let row = SpecRow(id: style.key, label: property.label, group: nil, property: property, spec: spec, source: nil)
				return Fact(
					id: style.key, label: property.label, value: formatter.plain(row), symbol: style.symbol,
					tint: spec.value.string == "None" ? .secondary : style.tint
				)
			}
		}

		let isFront = device.frontCameras.contains { $0.id == camera.id }
		title = device.cameraLabel(for: camera)
		subtitle = isFront ? "Front Camera" : "Rear Camera"
		optics = facts([
			("aperture", "camera.aperture", .orange),
			("focalLength", "arrow.left.and.right", .blue),
			("fieldOfView", camera.isUltraWide ? "field.of.view.ultrawide" : "field.of.view.wide", .teal),
			("pixelSize", "square.grid.3x3", .purple),
			("lensElements", "square.stack.3d.up", .indigo),
		])
		capture = facts([
			("stabilisation", "gyroscope", .green),
			("cameraAutofocus", "viewfinder", .yellow),
			("cameraVideo", "video", .red),
			("slowMotion", "slowmo", .pink),
		])
		focalLength = camera.specs["focalLength"]?.value.number
		focalLengths = isFront ? [] : device.rearCameras.compactMap { $0.specs["focalLength"]?.value.number }
	}
}

/// Cameras in a list, each with its lens at the end to open. The front ones have a drawing of where they are.
private struct CameraRows: View {
	@Environment(\.catalogue) private var catalogue
	@SpecVisibilitySetting private var specVisibility
	let device: Device
	let cameras: [SpecGroup]
	let isFront: Bool

	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			ForEach(cameras) { camera in
				HStack(spacing: 16) {
					if isFront {
						FrontCameraDrawing(device: device, camera: camera)
					}
					VStack(alignment: .leading, spacing: 2) {
						Text(cameras.count > 1 ? camera.name : isFront ? "Front Camera" : "Rear Camera")
							.font(.caption)
							.foregroundStyle(.secondary)
						LensTitle(device: device, camera: camera)
					}
					Spacer(minLength: 0)
					let details = LensDetails(camera, of: device, in: catalogue, visibility: specVisibility)
					if !details.isEmpty {
						LensButton(details: details, diameter: 32)
					}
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
