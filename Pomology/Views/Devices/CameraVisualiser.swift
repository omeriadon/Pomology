import SwiftUI

/// Visualiser for a device's rear camera system (and front camera if present), with leader lines
/// radiating from each lens circle to its field-of-view symbol and label.
struct DeviceCameraVisualiser: View {
	let device: Device

	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			if !device.rearCameras.isEmpty {
				RearCameraBox(device: device, lenses: device.rearCameras)
			}
			if let front = device.frontCamera {
				FrontCameraCard(device: device, camera: front)
			}
		}
	}
}

private struct RearCameraBox: View {
	let device: Device
	let lenses: [SpecGroup]

	private var boxHeight: CGFloat {
		lenses.count == 1 ? 144 : 188
	}

	private var imageAspect: CGFloat {
		device.category == "ipad" ? 1.03 : 1.25
	}

	var body: some View {
		GeometryReader { geo in
			let width = geo.size.width
			let height = geo.size.height
			let imageHeight: CGFloat = lenses.count == 1 ? 94 : 106
			let imageWidth = imageHeight * imageAspect
			let imageCenterX = width / 2
			let imageCenterY = height / 2
			let imageRect = CGRect(
				x: imageCenterX - imageWidth / 2,
				y: imageCenterY - imageHeight / 2,
				width: imageWidth,
				height: imageHeight
			)
			let items = callouts(imageRect: imageRect, boxWidth: width, boxHeight: height)

			ZStack {
				// Leader lines drawn from each lens circle centre to its callout label.
				Canvas { context, _ in
					let lineStyle = StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round)
					let strokeColor = Color.secondary.opacity(0.45)

					for callout in items {
						var path = Path()
						path.move(to: callout.lensPoint)
						if abs(callout.lensPoint.y - callout.labelAnchor.y) > 2 {
							let elbowX = callout.side == .left
								? imageRect.minX - 10
								: imageRect.maxX + 10
							path.addLine(to: CGPoint(x: elbowX, y: callout.labelAnchor.y))
						}
						path.addLine(to: callout.labelAnchor)
						context.stroke(path, with: .color(strokeColor), style: lineStyle)

						let dot = CGRect(
							x: callout.lensPoint.x - 2.5,
							y: callout.lensPoint.y - 2.5,
							width: 5,
							height: 5
						)
						context.fill(Path(ellipseIn: dot), with: .color(strokeColor))
					}
				}

				// Rear camera module artwork centred in the middle of the box.
				CameraModuleArt(asset: device.rearCameraAsset, lensCount: lenses.count)
					.frame(width: imageWidth, height: imageHeight)
					.position(x: imageCenterX, y: imageCenterY)

				// Callout labels on the left and right.
				ForEach(items) { callout in
					LensCalloutLabel(
						lens: callout.lens,
						label: device.cameraLabel(for: callout.lens),
						isSingleLens: lenses.count == 1,
						showsMacro: callout.lens.id == "ultra-wide" && device.supportsMacroPhotography,
						alignment: callout.side == .left ? .trailing : .leading
					)
					.frame(width: callout.maxLabelWidth, alignment: callout.side == .left ? .trailing : .leading)
					.position(
						x: callout.side == .left
							? callout.labelAnchor.x - callout.maxLabelWidth / 2 - 6
							: callout.labelAnchor.x + callout.maxLabelWidth / 2 + 6,
						y: callout.labelAnchor.y
					)
				}
			}
		}
		.frame(height: boxHeight)
		.background(.quaternary.opacity(0.45), in: .rect(cornerRadius: 18, style: .continuous))
		.clipShape(.rect(cornerRadius: 18, style: .continuous))
	}

	private struct LensCallout: Identifiable {
		enum Side { case left, right }
		let id: String
		let lens: SpecGroup
		let side: Side
		let lensPoint: CGPoint
		let labelAnchor: CGPoint
		let maxLabelWidth: CGFloat
	}

	/// Normalised `(x, y)` lens circle centre within Apple's compare-page `Camera.png` image.
	private func normalizedLensCenter(for lens: SpecGroup, index: Int) -> CGPoint {
		if device.category == "ipad" {
			if lenses.count == 1 {
				return CGPoint(x: 0.42, y: 0.43)
			}
			return index == 0 ? CGPoint(x: 0.42, y: 0.43) : CGPoint(x: 0.42, y: 0.74)
		}

		// iPhone layouts (all compare-page images are 174×140 with lenses in the left bump/plateau).
		if lenses.count == 1 {
			// iPhone Air has a wider plateau with the lens slightly further in; older single-lens models sit in the corner.
			return device.line == "air" ? CGPoint(x: 0.26, y: 0.34) : CGPoint(x: 0.22, y: 0.28)
		}

		if lenses.count == 2 {
			// iPhone 13, 14, 15 (non-Pro) have diagonal lenses; 11, 12, 16, 17, X, XS have vertical lenses; 7/8 Plus have horizontal.
			let year = device.year ?? 0
			let isDiagonal = (2021 ... 2023).contains(year) && device.line != "pro" && device.line != "pro-max"
			let isHorizontal = year <= 2017 && (device.id.contains("7-plus") || device.id.contains("8-plus"))
			if isDiagonal {
				return index == 0 ? CGPoint(x: 0.26, y: 0.34) : CGPoint(x: 0.42, y: 0.55)
			}
			if isHorizontal {
				return index == 0 ? CGPoint(x: 0.22, y: 0.29) : CGPoint(x: 0.36, y: 0.29)
			}
			return index == 0 ? CGPoint(x: 0.26, y: 0.34) : CGPoint(x: 0.26, y: 0.56)
		}

		// Triple-lens Pro iPhones (11 Pro through 18 Pro Max): triangle on the left half of the image.
		switch lens.id {
			case "main":
				return CGPoint(x: 0.26, y: 0.34)
			case "ultra-wide":
				return CGPoint(x: 0.26, y: 0.56)
			case "telephoto":
				return CGPoint(x: 0.43, y: 0.45)
			default:
				return index == 0
					? CGPoint(x: 0.26, y: 0.34)
					: (index == 1 ? CGPoint(x: 0.26, y: 0.56) : CGPoint(x: 0.43, y: 0.45))
		}
	}

	private func callouts(imageRect: CGRect, boxWidth: CGFloat, boxHeight: CGFloat) -> [LensCallout] {
		let horizontalPadding: CGFloat = 14
		let gapFromImage: CGFloat = 18
		let leftAnchorX = imageRect.minX - gapFromImage
		let rightAnchorX = imageRect.maxX + gapFromImage
		let leftMaxW = max(72, leftAnchorX - horizontalPadding)
		let rightMaxW = max(72, boxWidth - rightAnchorX - horizontalPadding)

		func point(norm: CGPoint) -> CGPoint {
			CGPoint(
				x: imageRect.minX + norm.x * imageRect.width,
				y: imageRect.minY + norm.y * imageRect.height
			)
		}

		if lenses.count == 1, let only = lenses.first {
			let lp = point(norm: normalizedLensCenter(for: only, index: 0))
			return [
				LensCallout(
					id: only.id,
					lens: only,
					side: .left,
					lensPoint: lp,
					labelAnchor: CGPoint(x: leftAnchorX, y: lp.y),
					maxLabelWidth: leftMaxW
				),
			]
		}

		if lenses.count == 2 {
			let first = lenses[0]
			let second = lenses[1]
			let p0 = point(norm: normalizedLensCenter(for: first, index: 0))
			let p1 = point(norm: normalizedLensCenter(for: second, index: 1))
			let topY = max(36, boxHeight * 0.26)
			let bottomY = min(boxHeight - 36, boxHeight * 0.74)
			return [
				LensCallout(
					id: first.id,
					lens: first,
					side: .left,
					lensPoint: p0,
					labelAnchor: CGPoint(x: leftAnchorX, y: topY),
					maxLabelWidth: leftMaxW
				),
				LensCallout(
					id: second.id,
					lens: second,
					side: .right,
					lensPoint: p1,
					labelAnchor: CGPoint(x: rightAnchorX, y: bottomY),
					maxLabelWidth: rightMaxW
				),
			]
		}

		// Three lenses: two well-spaced labels on the left (top & bottom), telephoto on the right.
		let main = lenses.first(where: { $0.id == "main" }) ?? lenses[0]
		let ultraWide = lenses.first(where: { $0.id == "ultra-wide" }) ?? lenses[1]
		let telephoto = lenses.first(where: { $0.id == "telephoto" }) ?? lenses[2]

		let pMain = point(norm: normalizedLensCenter(for: main, index: 0))
		let pUltraWide = point(norm: normalizedLensCenter(for: ultraWide, index: 1))
		let pTelephoto = point(norm: normalizedLensCenter(for: telephoto, index: 2))

		let topLabelY: CGFloat = 38
		let bottomLabelY: CGFloat = boxHeight - 38

		return [
			LensCallout(
				id: main.id,
				lens: main,
				side: .left,
				lensPoint: pMain,
				labelAnchor: CGPoint(x: leftAnchorX, y: topLabelY),
				maxLabelWidth: leftMaxW
			),
			LensCallout(
				id: ultraWide.id,
				lens: ultraWide,
				side: .left,
				lensPoint: pUltraWide,
				labelAnchor: CGPoint(x: leftAnchorX, y: bottomLabelY),
				maxLabelWidth: leftMaxW
			),
			LensCallout(
				id: telephoto.id,
				lens: telephoto,
				side: .right,
				lensPoint: pTelephoto,
				labelAnchor: CGPoint(x: rightAnchorX, y: pTelephoto.y),
				maxLabelWidth: rightMaxW
			),
		]
	}
}

private struct LensCalloutLabel: View {
	let lens: SpecGroup
	let label: String
	let isSingleLens: Bool
	let showsMacro: Bool
	let alignment: HorizontalAlignment

	var body: some View {
		VStack(alignment: alignment, spacing: 3) {
			HStack(spacing: 4) {
				lensSymbol
				if showsMacro {
					Image(systemName: "camera.macro")
						.imageScale(.small)
						.foregroundStyle(.secondary)
				}
			}
			Text(label)
				.font(.caption.weight(.medium))
				.multilineTextAlignment(alignment == .trailing ? .trailing : .leading)
				.fixedSize(horizontal: false, vertical: true)
		}
	}

	@ViewBuilder private var lensSymbol: some View {
		if isSingleLens || lens.id == "main" {
			Image(systemName: "field.of.view.wide")
				.imageScale(.small)
				.foregroundStyle(.secondary)
		} else if lens.id == "ultra-wide" {
			Image(systemName: "field.of.view.ultrawide")
				.imageScale(.small)
				.foregroundStyle(.secondary)
		} else if lens.id == "telephoto" {
			Image("field.of.view.telephoto")
				.imageScale(.small)
				.foregroundStyle(.secondary)
		} else {
			Image(systemName: "field.of.view.wide")
				.imageScale(.small)
				.foregroundStyle(.secondary)
		}
	}
}

private struct FrontCameraCard: View {
	let device: Device
	let camera: SpecGroup

	var body: some View {
		HStack(spacing: 14) {
			CatalogueImage(asset: device.frontCameraAsset) {
				Image(systemName: "person.crop.rectangle")
					.font(.title3)
					.foregroundStyle(.secondary)
					.frame(width: 44, height: 32)
			}
			.frame(width: 52, height: 36)

			VStack(alignment: .leading, spacing: 2) {
				Text("Front Camera")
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
		.padding(.horizontal, 14)
		.padding(.vertical, 12)
		.background(.quaternary.opacity(0.45), in: .rect(cornerRadius: 16, style: .continuous))
	}
}

/// Shows the downloaded compare camera image when available, or a clean schematic camera bump fallback.
private struct CameraModuleArt: View {
	let asset: String
	let lensCount: Int

	var body: some View {
		CatalogueImage(asset: asset) {
			CameraBumpSchematic(lensCount: lensCount)
		}
	}
}

private struct CameraBumpSchematic: View {
	let lensCount: Int

	var body: some View {
		GeometryReader { geo in
			let side = min(geo.size.width, geo.size.height)
			ZStack {
				RoundedRectangle(cornerRadius: side * 0.24, style: .continuous)
					.fill(.primary.opacity(0.06))
					.overlay {
						RoundedRectangle(cornerRadius: side * 0.24, style: .continuous)
							.strokeBorder(.primary.opacity(0.25), lineWidth: 1.25)
					}

				if lensCount == 1 {
					lensRing(diameter: side * 0.44)
				} else if lensCount == 2 {
					VStack(spacing: side * 0.1) {
						lensRing(diameter: side * 0.34)
						lensRing(diameter: side * 0.34)
					}
				} else {
					let d = side * 0.32
					lensRing(diameter: d)
						.position(x: side * 0.31, y: side * 0.30)
					lensRing(diameter: d)
						.position(x: side * 0.31, y: side * 0.70)
					lensRing(diameter: d)
						.position(x: side * 0.69, y: side * 0.50)
				}
			}
			.frame(width: side, height: side)
			.frame(maxWidth: .infinity, maxHeight: .infinity)
		}
	}

	private func lensRing(diameter: CGFloat) -> some View {
		Circle()
			.fill(.primary.opacity(0.14))
			.overlay {
				Circle()
					.strokeBorder(.primary.opacity(0.45), lineWidth: 1.5)
			}
			.overlay {
				Circle()
					.fill(.primary.opacity(0.32))
					.frame(width: diameter * 0.42, height: diameter * 0.42)
			}
			.frame(width: diameter, height: diameter)
	}
}
