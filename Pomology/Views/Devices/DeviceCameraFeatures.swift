import SwiftUI

/// Symbols for a device's camera capabilities, grouped and dimmed when the model doesn't support them.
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

	private struct Section: Identifiable {
		let title: String
		let features: [Feature]
		var id: String { title }
	}

	@Environment(\.dynamicTypeSize) private var typeSize
	let device: Device

	private static let dimmed = 0.22

	private var specs: [String: Spec] { device.specs }

	private var sections: [Section] {
		rearSections + [frontSection].filter { !$0.features.isEmpty }
	}

	/// A spec that isn't recorded has no symbol, so it's never shown as "No".
	private var frontSection: Section {
		func feature(_ key: String, _ title: String, _ symbol: String) -> Feature? {
			specs[key]?.value.bool.map { Feature(key: key, title: title, symbol: .system(symbol), isAvailable: $0) }
		}
		return Section(title: String(localized: "FRONT CAMERA"), features: [
			feature("centreStage", String(localized: "Centre Stage"), "person.fill.viewfinder"),
			feature("deskView", String(localized: "Desk View"), "deskview"),
		].compactMap(\.self))
	}

	private var rearSections: [Section] {
		guard device.category == "iphone" else { return [] }

		let style = specs["photographicStyles"]?.value.string
		let styleTitle = switch style {
			case "3rd Generation": "Photographic\nStyles 3"
			case "2nd Generation": "Photographic\nStyles 2"
			default: "Photographic\nStyles"
		}
		let hasStyles = style != nil && style != "None"

		let log = specs["appleLog"]?.value.string
		let isLog2 = log == "Apple Log 2"
		let hasLog = log != nil && log != "None"

		let photo: [Feature] = [
			Feature(
				key: "variableAperture",
				title: "Variable\nAperture",
				symbol: .system("camera.aperture"),
				isAvailable: specs["variableAperture"]?.value.bool == true
			),
			Feature(
				key: "nightMode",
				title: "Night\nMode",
				symbol: .system("moon.fill"),
				isAvailable: specs["nightMode"]?.value.bool == true
			),
			Feature(
				key: "photographicStyles",
				title: styleTitle,
				symbol: .custom("smallcircle.grid.dotted.xaxis.bold.yaxis.bold"),
				isAvailable: hasStyles
			),
			Feature(
				key: "spatialPhotos",
				title: "Spatial\nPhotos",
				symbol: .system("spatial.capture"),
				isAvailable: specs["spatialPhotos"]?.value.bool == true
			),
			Feature(
				key: "proRAW",
				title: "Apple\nProRAW",
				letters: "ProRAW",
				isAvailable: specs["proRAW"]?.value.bool == true
			),
		]

		let video: [Feature] = [
			Feature(
				key: "cinematicVideo",
				title: "Cinematic\nVideo",
				symbol: .custom("cinematic.video"),
				isAvailable: specs["cinematicVideo"]?.value.bool == true
			),
			Feature(
				key: "actionMode",
				title: "Action\nMode",
				symbol: .custom("figure.run.motion"),
				isAvailable: specs["actionMode"]?.value.bool == true
			),
			Feature(
				key: "spatialVideo",
				title: "Spatial\nVideo",
				symbol: .system("spatial.capture"),
				isAvailable: specs["spatialVideo"]?.value.bool == true
			),
			Feature(
				key: "dualCapture",
				title: "Dual\nCapture",
				symbol: .custom("person.crop.pip"),
				isAvailable: specs["dualCapture"]?.value.bool == true
			),
			Feature(
				key: "audioMix",
				title: "Audio\nMix",
				symbol: .system("waveform.and.person"),
				isAvailable: specs["audioMix"]?.value.bool == true
			),
		]

		let proVideo: [Feature] = [
			Feature(
				key: "proRes",
				title: "ProRes\nVideo",
				letters: "ProRes",
				isAvailable: specs["proRes"]?.value.bool == true
			),
			Feature(
				key: "proResRAW",
				title: "ProRes\nRAW",
				letters: "ProRes\nRAW",
				isAvailable: specs["proResRAW"]?.value.bool == true
			),
			Feature(
				key: "appleLog",
				title: isLog2 ? "Apple\nLog 2" : "Apple\nLog",
				letters: isLog2 ? "LOG 2" : "LOG",
				isAvailable: hasLog
			),
			Feature(
				key: "genlock",
				title: "Genlock",
				symbol: .custom("lock.video"),
				isAvailable: specs["genlock"]?.value.bool == true
			),
		]

		return [
			Section(title: "PHOTO", features: photo),
			Section(title: "VIDEO", features: video),
			Section(title: "PRO", features: proVideo),
		]
	}

	var hasItems: Bool {
		!sections.isEmpty
	}

	/// The specs this shows, so the rows below don't repeat them.
	var shownKeys: Set<String> {
		Set(sections.flatMap(\.features).map(\.key))
	}

	var body: some View {
		if hasItems {
			let sections = sections
			DiagramPanel { zoom in
				VStack(spacing: 18) {
					ForEach(Array(sections.enumerated()), id: \.element.id) { index, section in
						if index > 0 { Divider() }
						VStack(spacing: 12) {
							Text(section.title)
								.font(.caption2.weight(.semibold))
								.tracking(0.8)
								.foregroundStyle(.tertiary)
								.accessibilityAddTraits(.isHeader)
							symbols(section.features, zoom: zoom)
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
			Group {
				if let letters = feature.letters {
					let isMultiline = letters.contains("\n")
					Text(letters)
						.font((isMultiline ? Font.caption : .callout).weight(.semibold))
						.fontDesign(.monospaced)
						.multilineTextAlignment(.center)
						.lineLimit(isMultiline ? 2 : 1)
						.minimumScaleFactor(0.75)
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
			case let .custom(name): Image(custom: name)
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
			ForEach(["macbook-pro-14-inch-proled-xdr-m5-max", "macbook-air-13-inch-mid-2009", "ipad-air-11-inch-m4", "iphone-18-pro", "iphone-16-pro"], id: \.self) { id in
				if let device = catalogue.device(id) { DeviceCameraFeatures(device: device) }
			}
		}
		.padding()
	}
}
