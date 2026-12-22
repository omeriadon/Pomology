import SwiftUI

/// Symbols for an iPhone's camera capabilities, dimmed when the model doesn't support them.
struct DeviceCameraFeatures: View {
	private struct Feature: Identifiable {
		let key: String
		let title: String
		var symbol: HardwareSymbol?
		/// Letters in place of a symbol.
		var letters: String?
		let isAvailable: Bool
		var accessibilityValue: String { isAvailable ? "Yes" : "No" }
		var id: String { key }
	}

	@Environment(\.dynamicTypeSize) private var typeSize
	let device: Device

	private static let dimmed = 0.22

	private var specs: [String: Spec] { device.specs }

	private var features: [Feature] {
		guard device.category == "iphone" else { return [] }
		let style = specs["photographicStyles"]?.value.string
		let styleTitle = switch style {
			case "3rd Generation": "Photographic\nStyles 3"
			case "2nd Generation": "Photographic\nStyles 2"
			default: "Photographic\nStyles"
		}
		let hasStyles = style != nil && style != "None"
		return [
			Feature(
				key: "variableAperture",
				title: "Variable\nAperture",
				symbol: .system("camera.aperture"),
				isAvailable: specs["variableAperture"]?.value.bool == true
			),
			Feature(
				key: "photographicStyles",
				title: styleTitle,
				symbol: .custom("smallcircle.grid.dotted.xaxis.bold.yaxis.bold"),
				isAvailable: hasStyles
			),
			Feature(
				key: "spatialVideo",
				title: "Spatial\nVideo",
				symbol: .system("spatial.capture"),
				isAvailable: specs["spatialVideo"]?.value.bool == true
			),
			Feature(
				key: "cinematicVideo",
				title: "Cinematic\nVideo",
				symbol: .custom("cinematic.video"),
				isAvailable: specs["cinematicVideo"]?.value.bool == true
			),
			Feature(
				key: "proRes",
				title: "ProRes\nVideo",
				letters: "ProRes",
				isAvailable: specs["proRes"]?.value.bool == true
			),
			Feature(
				key: "proRAW",
				title: "Apple\nProRAW",
				letters: "ProRAW",
				isAvailable: specs["proRAW"]?.value.bool == true
			),
		]
	}

	var hasItems: Bool {
		!features.isEmpty
	}

	/// The specs this shows, so the rows below don't repeat them.
	var shownKeys: Set<String> {
		Set(features.map(\.key))
	}

	var body: some View {
		if hasItems {
			DiagramPanel { zoom in
				symbols(zoom)
					.frame(maxWidth: 320 * zoom)
			}
		}
	}

	/// Centred rows of three, or pairs when the text is very large.
	private func symbols(_ zoom: CGFloat) -> some View {
		let features = features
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
			Group {
				if let letters = feature.letters {
					Text(letters)
						.font(.callout.weight(.semibold))
						.fontDesign(.monospaced)
						.lineLimit(1)
						.minimumScaleFactor(0.8)
				} else if let symbol = feature.symbol {
					image(symbol)
						.font(.title2)
				}
			}
			.frame(minHeight: 28)
			.accessibilityHidden(true)
			Text(feature.title)
				.font((isSmall ? Font.caption2 : .caption).weight(.medium))
				.multilineTextAlignment(.center)
		}
		.opacity(feature.isAvailable ? 1 : Self.dimmed)
		.accessibilityElement(children: .combine)
		.accessibilityValue(feature.accessibilityValue)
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
			ForEach(["iphone-18-pro", "iphone-16-pro", "iphone-13", "iphone-12"], id: \.self) { id in
				if let device = catalogue.device(id) { DeviceCameraFeatures(device: device) }
			}
		}
		.padding()
	}
}
