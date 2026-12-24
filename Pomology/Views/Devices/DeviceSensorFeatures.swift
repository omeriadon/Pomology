import Defaults
import SwiftUI

/// An Apple Watch's back with its health sensors labelled, over a list of its other sensors. Ones a model doesn't have come last, dimmed.
struct DeviceSensorFeatures: View {
	private struct Feature: Identifiable {
		let keys: [String]
		let title: String
		var detail: String?
		let symbol: String
		let isAvailable: Bool
		var id: String { title }
	}

	@Environment(\.dynamicTypeSize) private var typeSize
	@Default(.units) private var units
	let device: Device

	private static let dimmed = 0.3

	/// A spec that isn't recorded is left out, so it's never shown as "No".
	private func feature(_ key: String, _ title: String, _ symbol: String) -> Feature? {
		device.specs[key]?.value.bool.map { Feature(keys: [key], title: title, symbol: symbol, isAvailable: $0) }
	}

	/// The sensors under the dome on the back.
	private var health: [Feature] {
		[
			feature("heartSensorOptical", String(localized: "Optical Heart"), "heart"),
			feature("heartSensorElectrical", String(localized: "Electrical Heart"), "waveform.path.ecg"),
			feature("bloodOxygenSensor", String(localized: "Blood Oxygen"), "lungs"),
			feature("temperatureSensor", String(localized: "Temperature"), "thermometer.medium"),
		].compactMap(\.self)
	}

	private var others: [Feature] {
		let depthGauge = device.specs["depthGauge"]?.value.bool.map { isAvailable in
			Feature(
				keys: ["depthGauge", "depthGaugeRange"],
				title: String(localized: "Depth Gauge"),
				detail: device.specs["depthGaugeRange"]?.value.number.map { units.text($0, unit: "m") },
				symbol: "water.waves.and.arrow.trianglehead.down",
				isAvailable: isAvailable
			)
		}
		return [
			feature("accelerometer", String(localized: "Accelerometer"), "move.3d"),
			feature("gyroscope", String(localized: "Gyroscope"), "gyroscope"),
			feature("ambientLightSensor", String(localized: "Ambient Light"), "sun.max"),
			feature("compass", String(localized: "Compass"), "safari"),
			feature("altimeter", String(localized: "Always-On Altimeter"), "mountain.2"),
			depthGauge,
			feature("waterTemperatureSensor", String(localized: "Water Temperature"), "thermometer.and.liquid.waves"),
			feature("siren", String(localized: "Emergency Siren"), "light.beacon.max"),
		].compactMap(\.self)
	}

	var hasItems: Bool {
		device.category == "watch" && !(health.isEmpty && others.isEmpty)
	}

	/// The specs this shows, so the rows below don't repeat them.
	var shownKeys: Set<String> {
		hasItems ? Set((health + others).flatMap(\.keys) + ["healthSensingSystem"]) : []
	}

	var body: some View {
		if hasItems {
			DiagramPanel { zoom in
				let back = back(zoom)
				let onBack = back == nil ? [] : health.filter(\.isAvailable)
				let listed = health.filter { feature in !onBack.contains { $0.id == feature.id } } + others
				VStack(spacing: 18) {
					if let back, !onBack.isEmpty {
						if device.specs["healthSensingSystem"]?.value.bool == true {
							Label("Health Sensing System", systemImage: "heart.text.square")
								.font(.caption.weight(.semibold))
								.accessibilityAddTraits(.isHeader)
						}
						CalloutDiagram(art: back.art, callouts: callouts(for: onBack, dome: back.dome), showsDiagonal: false, gap: 18)
						if !listed.isEmpty { Divider() }
					}
					list(listed.filter(\.isAvailable) + listed.filter { !$0.isAvailable }, columns: typeSize.isAccessibilitySize ? 1 : zoom > 1 ? 3 : 2)
				}
				.frame(maxWidth: 320 * zoom)
			}
		}
	}

	private func back(_ zoom: CGFloat) -> (art: DiagramArt, dome: CGRect)? {
		let height = device.number("height") ?? 45, width = device.number("width") ?? 38
		return DeviceDrawing.watchBack(device, scale: min(136 / height, 112 / width) * zoom)
	}

	/// Shared between the two sides. Apple doesn't say where each sensor is under the dome, so the lines stop at its edge.
	private func callouts(for features: [Feature], dome: CGRect) -> [DiagramCallout] {
		let half = (features.count + 1) / 2
		let sides: [(DiagramCallout.Side, [Feature])] = features.count == 1
			? [(.right, features)]
			: [(.left, Array(features.prefix(half))), (.right, Array(features.dropFirst(half)))]
		return sides.flatMap { side, features in
			features.enumerated().map { index, feature in
				let angle = features.count == 1 ? 0 : (index == 0 ? -1 : 1) * CGFloat.pi / 5
				let x = dome.midX + cos(angle) * dome.width / 2 * (side == .left ? -1 : 1)
				return DiagramCallout(
					id: feature.id, title: feature.title,
					points: [CGPoint(x: x, y: dome.midY + sin(angle) * dome.height / 2)], side: side, hasDot: true
				)
			}
		}
	}

	private func list(_ features: [Feature], columns: Int) -> some View {
		VStack(alignment: .leading, spacing: 12) {
			ForEach(Array(stride(from: 0, to: features.count, by: columns)), id: \.self) { start in
				HStack(alignment: .top, spacing: 12) {
					ForEach(start ..< start + columns, id: \.self) { index in
						Group {
							if index < features.count { item(features[index]) } else { Color.clear.frame(height: 0) }
						}
						.frame(maxWidth: .infinity, alignment: .leading)
					}
				}
			}
		}
	}

	private func item(_ feature: Feature) -> some View {
		HStack(alignment: .firstTextBaseline, spacing: 8) {
			Image(systemName: feature.symbol)
				.font(.footnote)
				.frame(width: 20)
				.accessibilityHidden(true)
			VStack(alignment: .leading, spacing: 1) {
				Text(feature.title)
					.font(.caption.weight(.medium))
				if let detail = feature.detail {
					Text(detail)
						.font(.caption2)
						.foregroundStyle(.secondary)
				}
			}
			.fixedSize(horizontal: false, vertical: true)
		}
		.compositingGroup()
		.opacity(feature.isAvailable ? 1 : Self.dimmed)
		.accessibilityElement(children: .combine)
		.accessibilityValue(feature.isAvailable ? "Yes" : "No")
	}
}

private struct SensorPreview: View {
	@Environment(\.catalogue) private var catalogue

	var body: some View {
		VStack(spacing: 16) {
			ForEach(["apple-watch-series-12-46mm", "apple-watch-ultra-4", "apple-watch-se-3rd-generation-44mm", "apple-watch-1st-generation-38mm"], id: \.self) { id in
				if let device = catalogue.device(id) { DeviceSensorFeatures(device: device) }
			}
		}
		.padding()
		.fontDesign(.monospaced)
		.background(.background)
	}
}

// As wide as the page's column on a phone, with the padding.
#Preview("Phone, light", traits: .fixedLayout(width: 355, height: 1500)) {
	SensorPreview().preferredColorScheme(.light)
}

#Preview("Wide, dark", traits: .fixedLayout(width: 720, height: 1500)) {
	SensorPreview().preferredColorScheme(.dark)
}
