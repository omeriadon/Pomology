import Defaults
import SwiftUI

/// Technical-drawing style graphic visualising a device's height, width, depth (and weight).
struct DeviceDimensionsGraphic: View {
	@Default(.units) private var units
	let device: Device

	private var heightMM: Double? { device.specs["height"]?.value.number }
	private var widthMM: Double? { device.specs["width"]?.value.number }
	private var depthMM: Double? { device.specs["depth"]?.value.number }
	private var weightG: Double? { device.specs["weight"]?.value.number }

	var hasDimensions: Bool {
		heightMM != nil && widthMM != nil
	}

	var body: some View {
		if let h = heightMM, let w = widthMM {
			let aspect = max(0.35, min(2.2, w / h))
			let shapeHeight: CGFloat = aspect > 1.25 ? 86 : 112
			let shapeWidth: CGFloat = min(170, shapeHeight * aspect)
			let sideThickness: CGFloat = depthMM.map { d in
				max(6, min(22, shapeHeight * (d / h) * 1.45))
			} ?? 8

			VStack(spacing: 14) {
				HStack(alignment: .bottom, spacing: 28) {
					// Front elevation with Height (left) and Width (top) dimension lines.
					HStack(alignment: .center, spacing: 10) {
						DimensionVerticalRule(label: formatted(h, unit: "mm"), length: shapeHeight)

						VStack(spacing: 8) {
							DimensionHorizontalRule(label: formatted(w, unit: "mm"), length: shapeWidth)

							RoundedRectangle(cornerRadius: cornerRadius(width: shapeWidth, height: shapeHeight), style: .continuous)
								.fill(.primary.opacity(0.05))
								.overlay {
									RoundedRectangle(cornerRadius: cornerRadius(width: shapeWidth, height: shapeHeight), style: .continuous)
										.strokeBorder(.primary.opacity(0.38), lineWidth: 1.25)
								}
								.frame(width: shapeWidth, height: shapeHeight)
						}
					}

					// Side profile with Depth dimension callout below.
					if let d = depthMM {
						VStack(spacing: 8) {
							Capsule(style: .continuous)
								.fill(.primary.opacity(0.05))
								.overlay {
									Capsule(style: .continuous)
										.strokeBorder(.primary.opacity(0.38), lineWidth: 1.25)
								}
								.frame(width: sideThickness, height: shapeHeight)

							VStack(spacing: 3) {
								DimensionTickLine(length: max(20, sideThickness + 10))
								Text(formatted(d, unit: "mm"))
									.font(.caption2.monospacedDigit())
									.foregroundStyle(.secondary)
									.fixedSize()
							}
						}
					}
				}
				.frame(maxWidth: .infinity)

				if let weightG {
					HStack(spacing: 6) {
						Image(systemName: "scalemass")
							.imageScale(.small)
							.foregroundStyle(.secondary)
						Text(formatted(weightG, unit: "g"))
							.font(.caption.monospacedDigit())
							.foregroundStyle(.secondary)
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 18)
			.background(.quaternary.opacity(0.45), in: .rect(cornerRadius: 18, style: .continuous))
		}
	}

	private func cornerRadius(width: CGFloat, height: CGFloat) -> CGFloat {
		min(width, height) * (device.category == "mac" ? 0.08 : 0.16)
	}

	private func formatted(_ value: Double, unit: String) -> String {
		let (converted, displayUnit) = units.convert(value, from: unit)
		let digits = converted == value ? 0 ... 2 : 0 ... 2
		return "\(converted.formatted(.number.precision(.fractionLength(digits))))\u{00A0}\(displayUnit)"
	}
}

private struct DimensionHorizontalRule: View {
	let label: String
	let length: CGFloat

	var body: some View {
		VStack(spacing: 4) {
			Text(label)
				.font(.caption2.monospacedDigit())
				.foregroundStyle(.secondary)
				.fixedSize()
			DimensionTickLine(length: length)
		}
	}
}

private struct DimensionVerticalRule: View {
	let label: String
	let length: CGFloat

	var body: some View {
		HStack(spacing: 6) {
			Text(label)
				.font(.caption2.monospacedDigit())
				.foregroundStyle(.secondary)
				.fixedSize()
			VStack(spacing: 0) {
				Rectangle()
					.fill(.secondary.opacity(0.5))
					.frame(width: 7, height: 1)
				Rectangle()
					.fill(.secondary.opacity(0.45))
					.frame(width: 1, height: max(8, length - 2))
				Rectangle()
					.fill(.secondary.opacity(0.5))
					.frame(width: 7, height: 1)
			}
		}
		.padding(.top, 20)
	}
}

private struct DimensionTickLine: View {
	let length: CGFloat

	var body: some View {
		HStack(spacing: 0) {
			Rectangle()
				.fill(.secondary.opacity(0.5))
				.frame(width: 1, height: 7)
			Rectangle()
				.fill(.secondary.opacity(0.45))
				.frame(width: max(8, length - 2), height: 1)
			Rectangle()
				.fill(.secondary.opacity(0.5))
				.frame(width: 1, height: 7)
		}
	}
}
