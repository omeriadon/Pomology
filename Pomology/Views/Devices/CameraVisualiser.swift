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
			} else if device.rearCameras.contains(where: hasDetails) {
				RearLensCards(device: device)
			}
			if !device.frontCameras.isEmpty {
				FrontCameraCard(device: device, cameras: device.frontCameras)
			}
		}
	}

	private func hasDetails(_ camera: SpecGroup) -> Bool {
		!LensRows.rows(for: camera, of: device, in: catalogue, visibility: specVisibility).isEmpty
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
						if let lens = item.kind.lens(in: device.rearCameras), hasDetails(lens) {
							LensButton(device: device, camera: lens, radius: item.width * scale / 2) {
								DiagramArtView(art: DeviceDrawing.lens(item, scale: scale), showsDiagonal: false)
							}
							.position(x: item.x * scale, y: item.y * scale)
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

/// Part of a drawing that opens into a camera's details. On iPhone and iPad it lifts into the card with Portal, the way the
/// status tag does. The Mac shows the card in a popover.
private struct LensButton<Tag: View>: View {
	let device: Device
	let camera: SpecGroup
	let radius: CGFloat
	@ViewBuilder let tag: Tag
	@State private var isShowing = false

	var body: some View {
		#if canImport(UIKit)
			LiftCard(tagRadius: radius, isHiddenAtRest: true, tagLabel: device.cameraLabel(for: camera)) {
				tag
			} card: {
				card
			}
		#else
			Button {
				isShowing = true
			} label: {
				// The drawing underneath already shows it.
				tag
					.opacity(0)
					.contentShape(.rect(cornerRadius: radius, style: .continuous))
			}
			.buttonStyle(.plain)
			.accessibilityLabel(device.cameraLabel(for: camera))
			.popover(isPresented: $isShowing, arrowEdge: .bottom) { card }
		#endif
	}

	private var card: some View {
		LensDetails(device: device, camera: camera)
			.padding(.horizontal, 16)
			.padding(.vertical, 14)
			.frame(maxWidth: 340)
	}
}

/// A lens's name and everything known about it.
private struct LensDetails: View {
	let device: Device
	let camera: SpecGroup

	var body: some View {
		VStack(alignment: .leading, spacing: 6) {
			LensTitle(device: device, camera: camera)
				.accessibilityAddTraits(.isHeader)
			LensRows(device: device, camera: camera)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}

/// The rear cameras' details on the page, for a device with no drawing to open them from.
private struct RearLensCards: View {
	let device: Device

	var body: some View {
		VStack(spacing: 14) {
			ForEach(device.rearCameras) { lens in
				LensDetails(device: device, camera: lens)
					.padding(.horizontal, 16)
					.padding(.vertical, 14)
					.background(.quaternary.opacity(0.45), in: .rect(cornerRadius: 18, style: .continuous))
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
	@Environment(\.catalogue) private var catalogue
	@SpecVisibilitySetting private var specVisibility
	let device: Device
	let cameras: [SpecGroup]

	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			ForEach(cameras) { camera in
				let hasDrawing = DeviceDrawing.frontCamera(device, camera: camera, scale: 1) != nil
				VStack(alignment: .leading, spacing: 6) {
					HStack(spacing: 16) {
						FrontCameraDrawing(device: device, camera: camera)
							.overlay {
								if hasDrawing, hasDetails(camera) {
									LensButton(device: device, camera: camera, radius: 14) {
										FrontCameraDrawing(device: device, camera: camera)
									}
								}
							}
						VStack(alignment: .leading, spacing: 2) {
							Text(cameras.count > 1 ? camera.name : "Front Camera")
								.font(.caption)
								.foregroundStyle(.secondary)
							LensTitle(device: device, camera: camera)
						}
						Spacer(minLength: 0)
					}
					if !hasDrawing {
						LensRows(device: device, camera: camera)
					}
				}
			}
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 14)
		.background(.quaternary.opacity(0.45), in: .rect(cornerRadius: 18, style: .continuous))
	}

	private func hasDetails(_ camera: SpecGroup) -> Bool {
		!LensRows.rows(for: camera, of: device, in: catalogue, visibility: specVisibility).isEmpty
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
