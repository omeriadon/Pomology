import SwiftUI

/// A device's screen seen edge-on, glowing upwards, with its brightnesses side by side above it and symbols for what else it can do.
struct DeviceDisplayDiagram: View {
	private struct Level: Identifiable {
		let name: String
		/// Missing where the screen doesn't have this brightness, or nobody gives a figure.
		let nits: Double?
		var id: String { name }
		var unit: String { nits == 1 ? "nit" : "nits" }
	}

	private struct Feature: Identifiable {
		let key: String
		let title: String
		var symbol: HardwareSymbol?
		/// Letters in place of a symbol.
		var letters: String?
		/// Turned on its side.
		var isSideways = false
		/// Drawn inside the symbol.
		var badge: String?
		let isAvailable: Bool
		var id: String { key }
	}

	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.dynamicTypeSize) private var typeSize
	let device: Device

	private static let dimmed = 0.22

	private var brightnesses: [(key: String, name: String)] {
		guard !device.screens.isEmpty else { return [] }
		return switch device.category {
			case "iphone", "ipad", "mac":
				[("brightnessMinimum", "Minimum"), ("brightnessTypical", "Typical"), ("brightnessHDR", "HDR"), ("brightnessOutdoor", "Outdoor")]
			case "homeview": [("brightnessMinimum", "Minimum"), ("brightnessTypical", "Typical")]
			case "watch": [("brightnessMinimum", "Minimum"), ("brightnessPeak", "Peak")]
			default: []
		}
	}

	private var specs: [String: Spec] { device.screens.first?.specs ?? [:] }

	private var displayName: String? { specs["displayName"]?.value.string }

	private var levels: [Level] {
		brightnesses.map { Level(name: $0.name, nits: specs[$0.key]?.value.number) }
	}

	/// The same ones for every device of a kind, so what a screen lacks is dimmed rather than missing.
	private var features: [Feature] {
		guard !device.screens.isEmpty else { return [] }
		let category = device.category
		var result: [Feature] = []
		func add(_ key: String, _ title: String, _ symbol: HardwareSymbol, isSideways: Bool = false) {
			let isAvailable = key == "refreshRate" ? (specs[key]?.value.number ?? 0) >= 120 : specs[key]?.value.bool == true
			result.append(Feature(key: key, title: title, symbol: symbol, isSideways: isSideways, isAvailable: isAvailable))
		}
		if ["iphone", "ipad", "mac"].contains(category) { add("refreshRate", "ProMotion", .custom("circle.motion")) }
		if ["iphone", "ipad", "mac"].contains(category) { add("trueTone", "True Tone", .system("slider.horizontal.below.sun.max")) }
		if ["iphone", "ipad", "mac"].contains(category) {
			let gamut = specs["wideColour"]?.value.string ?? ""
			let isWide = gamut.hasPrefix("P3")
			result.append(Feature(key: "wideColour", title: isWide && gamut != "P3" ? gamut : "Wide Colour", letters: "P3", isAvailable: isWide))
		}
		if ["iphone", "watch"].contains(category) {
			let name = category == "watch" ? "applewatch" : device.line == "duo" ? "iphone.duo" : "iphone"
			add("alwaysOn", "Always-On", .custom("\(name).always.on.display"))
		}
		if category == "watch" { add("wideAngleOLED", "Wide-Angle OLED", .system("field.of.view.ultrawide")) }
		if category == "mac" { add("touchscreen", "Touchscreen", .system("hand.tap")) }
		if let symbol = antireflectiveSymbol { add("antireflective", "Anti-\nreflective", symbol, isSideways: device.line == "duo") }
		if category == "iphone" { result.append(glass) }
		if ["ipad", "mac"].contains(category) { add("nanoTexture", "Nano-Texture Option", .system("circle.hexagongrid")) }
		if category == "ipad" { add("fullyLaminated", "Laminated", .system("rectangle.on.rectangle")) }
		return result
	}

	/// A shield numbered by its generation of Ceramic Shield, or an empty one on ordinary glass.
	private var glass: Feature {
		// Only one of the iPhone Duo's screens has it.
		let shield = device.screens.lazy.compactMap { $0.specs["cover"]?.value.string }.first { $0.hasPrefix("Ceramic Shield") }
		return Feature(
			key: "cover", title: shield?.replacing("Ceramic ", with: "Ceramic\n") ?? specs["cover"]?.value.string ?? "Glass", symbol: .system("shield"),
			badge: shield.map { $0.hasSuffix("2") ? "2" : "1" }, isAvailable: shield != nil
		)
	}

	/// The iPhone Duo's open screen is shaped like an iPad on its side.
	private var antireflectiveSymbol: HardwareSymbol? {
		switch device.category {
			case "iphone": .custom(device.line == "duo" ? "ipad.display.clean" : "iphone.display.clean")
			case "ipad": .custom("ipad.display.clean")
			case "mac": .system("laptopcomputer.display.clean")
			default: nil
		}
	}

	/// The same for every device whose diagram looks the same.
	var signature: String {
		([device.category, displayName ?? ""] + levels.map { "\($0.name) \($0.nits ?? 0)" } + features.map { "\($0.title) \($0.symbol.map { "\($0)" } ?? "") \($0.isAvailable)" }).joined(separator: "|")
	}

	var hasItems: Bool {
		displayName != nil || !levels.isEmpty || !features.isEmpty
	}

	/// The specs this shows, so the rows below don't repeat them. A spec that differs between two screens stays in the rows.
	var shownKeys: Set<String> {
		var keys = Set(features.map(\.key))
		keys.formUnion(brightnesses.map(\.key))
		if displayName != nil { keys.insert("displayName") }
		// Not known on the oldest iPhones, which the row says.
		if specs["wideColour"]?.value.string == nil { keys.remove("wideColour") }
		return keys.filter { key in device.screens.allSatisfy { $0.specs[key]?.value == specs[key]?.value } }
	}

	var body: some View {
		if hasItems {
			DiagramPanel { zoom in
				VStack(spacing: 20) {
					screen
					if !features.isEmpty { symbols(zoom) }
				}
				.frame(maxWidth: 320 * zoom)
			}
		}
	}

	private var screen: some View {
		VStack(spacing: 0) {
			LazyVGrid(columns: columns(levels.count), spacing: 12) {
				ForEach(levels) { level in
					VStack(spacing: 1) {
						Text(level.name)
							.font(.caption)
							.foregroundStyle(.secondary)
						Text(level.nits?.formatted() ?? "–")
							.font(.headline)
							.monospacedDigit()
						Text(level.unit)
							.font(.caption2)
							.foregroundStyle(.secondary)
							.opacity(level.nits == nil ? 0 : 1)
					}
					.opacity(level.nits == nil ? Self.dimmed : 1)
					.accessibilityElement(children: .ignore)
					.accessibilityLabel("\(level.name) brightness")
					.accessibilityValue(level.nits.map { "\($0.formatted()) \(level.unit)" } ?? "Not available")
				}
			}
			.padding(.bottom, levels.isEmpty ? 0 : 46)
			screenEdge
			if let displayName {
				Text(displayName)
					.font(.subheadline.weight(.semibold))
					.padding(.top, 8)
			}
		}
	}

	/// The screen itself, with a soft glow above it that's a little stronger on brighter screens.
	private var screenEdge: some View {
		let strength = min((levels.compactMap(\.nits).max() ?? 0) / 3000, 1)
		// White light wouldn't show on a light background.
		let light: Color = colorScheme == .dark ? .white : .blue
		// Blue looks weaker on a light background than white does on a dark one.
		let opacity = (colorScheme == .dark ? 0.35 : 0.7) + 0.25 * strength
		let spill: CGFloat = 24
		return Capsule()
			.frame(height: 5)
			.background(alignment: .bottom) {
				// Cut off along the bottom of the screen, so no light goes down.
				Color.clear
					.frame(height: 64)
					.overlay(alignment: .bottom) {
						Capsule()
							.fill(light.opacity(opacity))
							.frame(height: 14)
							.padding(.horizontal, spill + 8)
							.blur(radius: 12 + 4 * strength)
					}
					.clipped()
					.padding(.horizontal, -spill)
			}
			.accessibilityHidden(true)
	}

	/// One row, or pairs when the text is very large.
	private func columns(_ count: Int) -> [GridItem] {
		Array(repeating: GridItem(.flexible(), spacing: 4, alignment: .top), count: max(typeSize.isAccessibilitySize ? min(count, 2) : count, 1))
	}

	/// One row of up to four, or centred rows of three.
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
					Text(letters).fontDesign(.monospaced).fontWeight(.semibold)
				} else if let symbol = feature.symbol {
					image(symbol)
				}
			}
			.font(.title2)
			.rotationEffect(.degrees(feature.isSideways ? 90 : 0))
			.overlay {
				if let badge = feature.badge {
					Text(badge)
						.font(.system(.caption2, design: .rounded, weight: .bold))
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
			ForEach(["macbook-pro-14-inch-proled-xdr-m5-max", "iphone-17-pro", "iphone-duo", "ipad-pro-11-inch-m5", "ipad-a16"], id: \.self) { id in
				if let device = catalogue.device(id) { DeviceDisplayDiagram(device: device) }
			}
		}
		.padding()
	}
}
