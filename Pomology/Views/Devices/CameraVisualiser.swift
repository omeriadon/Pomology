import SwiftUI

/// A device's cameras on a drawing of its back, with everything else in the camera labelled, each lens's details, and where its front cameras are.
struct DeviceCameraVisualiser: View {
	let device: Device

	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			if !device.rearCameras.isEmpty, let width = DeviceDrawing.cameraWidth(device), let layout = CameraLayout(device, within: width) {
				DiagramPanel { zoom in
					rear(layout, width: width, zoom: zoom)
				}
			}
			RearLensCards(device: device)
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

/// A card for each lens on the back, side by side where there's room.
private struct RearLensCards: View {
	@Environment(\.catalogue) private var catalogue
	@SpecVisibilitySetting private var specVisibility
	let device: Device

	var body: some View {
		let lenses = device.rearCameras.filter { !LensRows.rows(for: $0, of: device, in: catalogue, visibility: specVisibility).isEmpty }
		if !lenses.isEmpty {
			let column = lenses.count > 1 ? GridItem(.adaptive(minimum: 260), spacing: 14, alignment: .top) : GridItem(.flexible())
			LazyVGrid(columns: [column], spacing: 14) {
				ForEach(lenses) { lens in
					VStack(alignment: .leading, spacing: 6) {
						LensTitle(device: device, camera: lens)
							.accessibilityAddTraits(.isHeader)
						LensRows(device: device, camera: lens)
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding(.horizontal, 16)
					.padding(.vertical, 14)
					.background(.quaternary.opacity(0.45), in: .rect(cornerRadius: 18, style: .continuous))
				}
			}
		}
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

/// What's known about one lens. Its resolution is already in its title, and anything unknown is left out.
private struct LensRows: View {
	@Environment(\.catalogue) private var catalogue
	@SpecVisibilitySetting private var specVisibility
	let device: Device
	let camera: SpecGroup

	var body: some View {
		let rows = Self.rows(for: camera, of: device, in: catalogue, visibility: specVisibility)
		if !rows.isEmpty {
			VStack(spacing: 0) {
				ForEach(rows) { row in
					// Always metric, because focal lengths are never given in inches.
					SpecRowView(row: row, units: .metric)
					if row.id != rows.last?.id { Divider() }
				}
			}
			.font(.subheadline)
		}
	}

	/// Like the drawings, these show in Simple too, unless they've been hidden one by one.
	static func rows(for camera: SpecGroup, of device: Device, in catalogue: Catalogue, visibility: SpecVisibility) -> [SpecRow] {
		catalogue.properties.compactMap { property in
			guard property.scope == .camera, !["cameraPosition", "megapixels"].contains(property.key),
			      !visibility.isExplicitlyHidden(property),
			      let spec = camera.specs[property.key], spec.value != .null
			else { return nil }
			return SpecRow(
				id: "lens.\(camera.id).\(property.key)", label: property.label, group: nil, property: property, spec: spec,
				source: spec.evidence?.first.flatMap { device.sources[$0.source] }
			)
		}
	}
}

private struct FrontCameraCard: View {
	let device: Device
	let cameras: [SpecGroup]

	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			ForEach(cameras) { camera in
				VStack(alignment: .leading, spacing: 6) {
					HStack(spacing: 16) {
						FrontCameraDrawing(device: device, camera: camera)
						VStack(alignment: .leading, spacing: 2) {
							Text(cameras.count > 1 ? camera.name : "Front Camera")
								.font(.caption)
								.foregroundStyle(.secondary)
							LensTitle(device: device, camera: camera)
						}
						Spacer(minLength: 0)
					}
					LensRows(device: device, camera: camera)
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
