import Defaults
import SwiftUI

/// Symbols for an Apple Watch's sensors, grouped by what they're for and dimmed when a model doesn't have them.
struct DeviceSensorFeatures: View {
	private struct Feature: Identifiable {
		let keys: [String]
		let title: String
		var detail: String?
		let symbol: String
		let isAvailable: Bool
		var id: String { title }
	}

	private struct Group: Identifiable {
		let title: String
		let features: [Feature]
		var id: String { title }
	}

	@Environment(\.dynamicTypeSize) private var typeSize
	@Default(.units) private var units
	let device: Device

	private static let dimmed = 0.22

	private var groups: [Group] {
		guard device.category == "watch" else { return [] }
		let specs = device.specs

		// A spec that isn't recorded has no tile, so it's never shown as "No".
		func feature(_ key: String, _ title: String, _ symbol: String) -> Feature? {
			specs[key]?.value.bool.map { Feature(keys: [key], title: title, symbol: symbol, isAvailable: $0) }
		}

		let depthGauge = specs["depthGauge"]?.value.bool.map { isAvailable in
			Feature(
				keys: ["depthGauge", "depthGaugeRange"],
				title: String(localized: "Depth Gauge"),
				detail: specs["depthGaugeRange"]?.value.number.map { units.text($0, unit: "m") },
				symbol: "water.waves.and.arrow.trianglehead.down",
				isAvailable: isAvailable
			)
		}

		return [
			Group(title: String(localized: "HEALTH"), features: [
				feature("heartSensorOptical", String(localized: "Optical Heart"), "heart"),
				feature("heartSensorElectrical", String(localized: "Electrical Heart"), "waveform.path.ecg"),
				feature("bloodOxygenSensor", String(localized: "Blood Oxygen"), "lungs"),
				feature("temperatureSensor", String(localized: "Temperature"), "thermometer.medium"),
			].compactMap(\.self)),
			Group(title: String(localized: "OUTDOORS"), features: [
				feature("compass", String(localized: "Compass"), "safari"),
				feature("altimeter", String(localized: "Always-On Altimeter"), "mountain.2"),
				feature("siren", String(localized: "Emergency Siren"), "light.beacon.max"),
				depthGauge,
				feature("waterTemperatureSensor", String(localized: "Water Temperature"), "thermometer.and.liquid.waves"),
			].compactMap(\.self)),
			Group(title: String(localized: "MOTION & LIGHT"), features: [
				feature("accelerometer", String(localized: "Accelerometer"), "move.3d"),
				feature("gyroscope", String(localized: "Gyroscope"), "gyroscope"),
				feature("ambientLightSensor", String(localized: "Ambient Light"), "sun.max"),
			].compactMap(\.self)),
		].filter { !$0.features.isEmpty }
	}

	var hasItems: Bool {
		!groups.isEmpty
	}

	/// The specs this shows, so the rows below don't repeat them.
	var shownKeys: Set<String> {
		Set(groups.flatMap(\.features).flatMap(\.keys))
	}

	var body: some View {
		let groups = groups
		if !groups.isEmpty {
			DiagramPanel { zoom in
				VStack(spacing: 18) {
					ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
						if index > 0 { Divider() }
						VStack(spacing: 12) {
							Text(group.title)
								.font(.caption2.weight(.semibold))
								.tracking(0.8)
								.foregroundStyle(.tertiary)
								.accessibilityAddTraits(.isHeader)
							symbols(group.features, zoom: zoom)
						}
					}
				}
				.frame(maxWidth: 320 * zoom)
			}
		}
	}

	/// One row of up to four, or centred rows of three.
	private func symbols(_ features: [Feature], zoom: CGFloat) -> some View {
		let perRow = typeSize.isAccessibilitySize ? 2 : features.count > 4 ? 3 : max(features.count, 1)
		return VStack(spacing: 16) {
			ForEach(Array(stride(from: 0, to: features.count, by: perRow)), id: \.self) { start in
				HStack(alignment: .top, spacing: 4) {
					ForEach(features[start ..< min(start + perRow, features.count)]) { feature in
						symbol(feature, isSmall: perRow > 3)
							.frame(maxWidth: 320 * zoom / CGFloat(perRow))
					}
				}
			}
		}
	}

	private func symbol(_ feature: Feature, isSmall: Bool) -> some View {
		VStack(spacing: 6) {
			Image(systemName: feature.symbol)
				.font(.title2)
				.frame(minHeight: 28)
				.accessibilityHidden(true)
			VStack(spacing: 2) {
				Text(feature.title)
					.font((isSmall ? Font.caption2 : .caption).weight(.medium))
				if let detail = feature.detail {
					Text(detail)
						.font(.caption2)
						.foregroundStyle(.secondary)
				}
			}
			.multilineTextAlignment(.center)
			.fixedSize(horizontal: false, vertical: true)
		}
		.opacity(feature.isAvailable ? 1 : Self.dimmed)
		.accessibilityElement(children: .combine)
		.accessibilityValue(feature.isAvailable ? "Yes" : "No")
	}
}

private struct SensorPreview: View {
	@Environment(\.catalogue) private var catalogue

	var body: some View {
		VStack(spacing: 16) {
			ForEach(["apple-watch-ultra-3", "apple-watch-se-3rd-generation-44mm", "apple-watch-1st-generation-38mm"], id: \.self) { id in
				if let device = catalogue.device(id) { DeviceSensorFeatures(device: device) }
			}
		}
		.padding()
		.fontDesign(.monospaced)
		.background(.background)
	}
}

#Preview("Phone, light", traits: .fixedLayout(width: 390, height: 1400)) {
	SensorPreview().preferredColorScheme(.light)
}

#Preview("Wide, dark", traits: .fixedLayout(width: 720, height: 1400)) {
	SensorPreview().preferredColorScheme(.dark)
}
