import SwiftUI

/// Symbols for a device's safety and satellite capabilities, dimmed when a model doesn't support them.
struct DeviceSafetyFeatures: View {
	private struct Feature: Identifiable {
		let id: String
		let keys: [String]
		let title: String
		let symbol: HardwareSymbol
		let isAvailable: Bool
	}

	@Environment(\.dynamicTypeSize) private var typeSize
	let device: Device

	private static let dimmed = 0.22

	private var features: [Feature] {
		guard ["iphone", "watch"].contains(device.category) else { return [] }
		let specs = device.specs
		let satellite = Set(specs["satellite"]?.value.strings ?? [])

		var result: [Feature] = [
			Feature(
				id: "crashDetection",
				keys: ["crashDetection"],
				title: "Crash\nDetection",
				symbol: .system("car.rear.and.tire.marks"),
				isAvailable: specs["crashDetection"]?.value.bool == true
			),
			Feature(
				id: "satellite.Emergency SOS",
				keys: ["satellite"],
				title: "Emergency\nSOS",
				symbol: .system("sos"),
				isAvailable: satellite.contains("Emergency SOS")
			),
		]

		if device.category == "iphone" || satellite.contains("Roadside Assistance") {
			result.append(Feature(
				id: "satellite.Roadside Assistance",
				keys: ["satellite"],
				title: "Roadside\nAssistance",
				symbol: .system("car"),
				isAvailable: satellite.contains("Roadside Assistance")
			))
		}

		result.append(Feature(
			id: "satellite.Find My",
			keys: ["satellite"],
			title: "Satellite\nFind My",
			symbol: .custom("findmy"),
			isAvailable: satellite.contains("Find My")
		))

		if device.category == "iphone" || satellite.contains("Messages") {
			result.append(Feature(
				id: "satellite.Messages",
				keys: ["satellite"],
				title: "Satellite\nMessages",
				symbol: .system("message"),
				isAvailable: satellite.contains("Messages")
			))
		}

		return result
	}

	var hasItems: Bool {
		!features.isEmpty
	}

	/// The specs this shows, so the rows below don't repeat them.
	var shownKeys: Set<String> {
		Set(features.flatMap(\.keys))
	}

	var body: some View {
		if hasItems {
			let items = features
			DiagramPanel { zoom in
				symbols(items, zoom: zoom)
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
			image(feature.symbol)
				.font(.title2)
				.frame(minHeight: 28)
				.accessibilityHidden(true)
			Text(feature.title)
				.font((isSmall ? Font.caption2 : .caption).weight(.medium))
				.multilineTextAlignment(.center)
		}
		.opacity(feature.isAvailable ? 1 : Self.dimmed)
		.accessibilityElement(children: .combine)
		.accessibilityValue(feature.isAvailable ? "Yes" : "No")
	}

	@ViewBuilder private func image(_ symbol: HardwareSymbol) -> some View {
		switch symbol {
			case let .system(name): Image(systemName: name)
			case let .custom(name): Image(name)
			case let .systemPair(first, second):
				HStack(spacing: 2) {
					Image(systemName: first)
					Image(systemName: second)
				}
		}
	}
}

#Preview {
	@Previewable @Environment(\.catalogue) var catalogue
	ScrollView {
		VStack(spacing: 16) {
			ForEach(["iphone-17-pro", "iphone-12", "apple-watch-ultra-3", "apple-watch-series-9-41mm"], id: \.self) { id in
				if let device = catalogue.device(id) { DeviceSafetyFeatures(device: device) }
			}
		}
		.padding()
	}
}
