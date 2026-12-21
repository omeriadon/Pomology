import Defaults
import SwiftUI

/// Technical-drawing style graphic using the device's SF Symbol for the main elevation
/// alongside a depth indicator and weight badge.
struct DeviceDimensionsGraphic: View {
	@Default(.units) private var units
	let device: Device

	private var heightMM: Double? { device.specs["height"]?.value.number }
	private var widthMM: Double? { device.specs["width"]?.value.number }
	private var depthMM: Double? { device.specs["depth"]?.value.number }
	private var weightG: Double? { device.specs["weight"]?.value.number }

	/// Whether the device is a thin slab where a vertical side-profile bar makes visual sense.
	private var usesSlabSideProfile: Bool {
		switch device.category {
			case "iphone", "ipad", "watch":
				true
			case "mac":
				device.line.hasPrefix("macbook")
			default:
				false
		}
	}

	var body: some View {
		if let h = heightMM, let w = widthMM {
			let symbolHeight: CGFloat = 82
			let ruleWidth: CGFloat = 88

			VStack(spacing: 14) {
				HStack(alignment: .bottom, spacing: 28) {
					// Main elevation: SF Symbol with Height (left) and Width (top) dimension lines.
					HStack(alignment: .center, spacing: 10) {
						DimensionVerticalRule(label: formatted(h, unit: "mm"), length: symbolHeight)

						VStack(spacing: 8) {
							DimensionHorizontalRule(label: formatted(w, unit: "mm"), length: ruleWidth)

							Image(systemName: device.symbol)
								.font(.system(size: 66, weight: .ultraLight))
								.foregroundStyle(.primary.opacity(0.65))
								.frame(width: ruleWidth, height: symbolHeight)
						}
					}

					// Second dimension: Depth.
					if let d = depthMM {
						if usesSlabSideProfile {
							let sideThickness = max(6, min(18, symbolHeight * (d / max(h, 1)) * 1.45))
							VStack(spacing: 8) {
								Capsule(style: .continuous)
									.fill(.primary.opacity(0.06))
									.overlay {
										Capsule(style: .continuous)
											.strokeBorder(.primary.opacity(0.38), lineWidth: 1.25)
									}
									.frame(width: sideThickness, height: symbolHeight)

								VStack(spacing: 3) {
									DimensionTickLine(length: max(22, sideThickness + 10))
									Text(formatted(d, unit: "mm"))
										.font(.caption2.monospacedDigit())
										.foregroundStyle(.secondary)
										.fixedSize()
								}
							}
						} else {
							VStack(spacing: 6) {
								Text("Depth")
									.font(.caption2)
									.foregroundStyle(.tertiary)
								DimensionTickLine(length: 52)
								Text(formatted(d, unit: "mm"))
									.font(.caption2.monospacedDigit())
									.foregroundStyle(.secondary)
									.fixedSize()
							}
							.padding(.bottom, 18)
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
