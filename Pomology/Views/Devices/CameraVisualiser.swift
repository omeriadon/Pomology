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
		lenses.count == 1 ? 128 : 156
	}

	var body: some View {
		GeometryReader { geo in
			let width = geo.size.width
			let height = geo.size.height
			let imageSize: CGFloat = lenses.count == 1 ? 86 : 112
			let imageCenterX = lenses.count == 1 ? width / 3 : width / 2
			let imageBottomY = height
			let imageTopY = imageBottomY - imageSize

			ZStack {
				// Leader lines drawn from each lens circle centre to its callout edge.
				Canvas { context, _ in
					let lineStyle = StrokeStyle(lineWidth: 1, lineCap: .round)
					let strokeColor = Color.secondary.opacity(0.45)

					for callout in callouts(
						imageCenterX: imageCenterX,
						imageTopY: imageTopY,
						imageSize: imageSize,
						boxWidth: width
					) {
						var path = Path()
						path.move(to: callout.lensPoint)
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

				// Rear camera module artwork anchored flush to the bottom of the box.
				CameraModuleArt(asset: device.rearCameraAsset, lensCount: lenses.count)
					.frame(width: imageSize, height: imageSize, alignment: .bottom)
					.position(x: imageCenterX, y: imageBottomY - imageSize / 2)

				// Callout labels on the left and right.
				ForEach(callouts(
					imageCenterX: imageCenterX,
					imageTopY: imageTopY,
					imageSize: imageSize,
					boxWidth: width
				)) { callout in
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

	private func callouts(
		imageCenterX: CGFloat,
		imageTopY: CGFloat,
		imageSize: CGFloat,
		boxWidth: CGFloat
	) -> [LensCallout] {
		let horizontalPadding: CGFloat = 14
		let gapFromImage: CGFloat = 18

		if lenses.count == 1, let only = lenses.first {
			let lensPoint = CGPoint(x: imageCenterX, y: imageTopY + imageSize * 0.45)
			let anchorX = imageCenterX + imageSize * 0.46 + gapFromImage
			let maxW = max(80, boxWidth - anchorX - horizontalPadding)
			return [
				LensCallout(
					id: only.id,
					lens: only,
					side: .right,
					lensPoint: lensPoint,
					labelAnchor: CGPoint(x: anchorX, y: lensPoint.y),
					maxLabelWidth: maxW
				),
			]
		}

		if lenses.count == 2 {
			let first = lenses[0]
			let second = lenses[1]
			let leftAnchorX = imageCenterX - imageSize * 0.48 - gapFromImage
			let rightAnchorX = imageCenterX + imageSize * 0.48 + gapFromImage
			let leftMaxW = max(72, leftAnchorX - horizontalPadding)
			let rightMaxW = max(72, boxWidth - rightAnchorX - horizontalPadding)

			let topY = imageTopY + imageSize * 0.34
			let bottomY = imageTopY + imageSize * 0.68
			return [
				LensCallout(
					id: first.id,
					lens: first,
					side: .left,
					lensPoint: CGPoint(x: imageCenterX - imageSize * 0.14, y: topY),
					labelAnchor: CGPoint(x: leftAnchorX, y: topY),
					maxLabelWidth: leftMaxW
				),
				LensCallout(
					id: second.id,
					lens: second,
					side: .right,
					lensPoint: CGPoint(x: imageCenterX + imageSize * 0.14, y: bottomY),
					labelAnchor: CGPoint(x: rightAnchorX, y: bottomY),
					maxLabelWidth: rightMaxW
				),
			]
		}

		// Three (or more) lenses: two on the left (top & bottom), one on the right (middle).
		let leftAnchorX = imageCenterX - imageSize * 0.50 - gapFromImage
		let rightAnchorX = imageCenterX + imageSize * 0.50 + gapFromImage
		let leftMaxW = max(72, leftAnchorX - horizontalPadding)
		let rightMaxW = max(72, boxWidth - rightAnchorX - horizontalPadding)

		let main = lenses.first(where: { $0.id == "main" }) ?? lenses[0]
		let ultraWide = lenses.first(where: { $0.id == "ultra-wide" }) ?? lenses[1]
		let telephoto = lenses.first(where: { $0.id == "telephoto" }) ?? lenses[2]

		let topY = imageTopY + imageSize * 0.30
		let midY = imageTopY + imageSize * 0.50
		let bottomY = imageTopY + imageSize * 0.72

		return [
			LensCallout(
				id: main.id,
				lens: main,
				side: .left,
				lensPoint: CGPoint(x: imageCenterX - imageSize * 0.16, y: topY),
				labelAnchor: CGPoint(x: leftAnchorX, y: topY),
				maxLabelWidth: leftMaxW
			),
			LensCallout(
				id: ultraWide.id,
				lens: ultraWide,
				side: .left,
				lensPoint: CGPoint(x: imageCenterX - imageSize * 0.16, y: bottomY),
				labelAnchor: CGPoint(x: leftAnchorX, y: bottomY),
				maxLabelWidth: leftMaxW
			),
			LensCallout(
				id: telephoto.id,
				lens: telephoto,
				side: .right,
				lensPoint: CGPoint(x: imageCenterX + imageSize * 0.16, y: midY),
				labelAnchor: CGPoint(x: rightAnchorX, y: midY),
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
			.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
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
