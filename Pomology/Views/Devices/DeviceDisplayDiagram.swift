import SwiftUI

/// A device's screen seen edge-on, with each of its brightnesses at its own height above it, and symbols for what else it can do.
struct DeviceDisplayDiagram: View {
	private struct Level: Identifiable {
		let name: String
		let nits: Double
		var id: String { name }
	}

	private struct Feature: Identifiable {
		let key: String
		let title: String
		let symbol: HardwareSymbol
		/// Turned on its side.
		var isSideways = false
		var id: String { key }
	}

	@Environment(\.colorScheme) private var colorScheme
	@ScaledMetric(relativeTo: .subheadline) private var lineHeight: CGFloat = 18
	let device: Device

	private static let brightnesses = [
		("brightnessMinimum", "Minimum"), ("brightnessTypical", "Typical"), ("brightnessHDR", "HDR"), ("brightnessOutdoor", "Outdoor"), ("brightnessPeak", "Peak"),
	]

	private var specs: [String: Spec] { device.screens.first?.specs ?? [:] }

	private var displayName: String? { specs["displayName"]?.value.string }

	/// Dimmest first. Brightnesses that are the same share a level.
	private var levels: [Level] {
		let known = Self.brightnesses.compactMap { key, name in specs[key]?.value.number.map { (name: name, nits: $0) } }
		return Dictionary(grouping: known, by: \.nits)
			.map { Level(name: $0.value.map(\.name).formatted(.list(type: .and)), nits: $0.key) }
			.sorted { $0.nits < $1.nits }
	}

	/// Only what the screen has. Anything without a symbol of its own stays in the rows.
	private var features: [Feature] {
		var result: [Feature] = []
		if device.category != "vision", let rate = specs["refreshRate"]?.value.number, rate >= 120 {
			result.append(Feature(key: "refreshRate", title: "ProMotion", symbol: .custom("circle.motion")))
		}
		if specs["alwaysOn"]?.value.bool == true {
			let name = device.category == "watch" ? "applewatch" : device.line == "duo" ? "iphone.duo" : "iphone"
			result.append(Feature(key: "alwaysOn", title: "Always-On", symbol: .custom("\(name).always.on.display")))
		}
		if specs["touchscreen"]?.value.bool == true {
			result.append(Feature(key: "touchscreen", title: "Touchscreen", symbol: .system("hand.tap")))
		}
		if specs["antireflective"]?.value.bool == true, let symbol = antireflectiveSymbol {
			result.append(Feature(key: "antireflective", title: "Antireflective", symbol: symbol, isSideways: device.line == "duo"))
		}
		if specs["nanoTexture"]?.value.bool == true {
			result.append(Feature(key: "nanoTexture", title: "Nano-Texture Option", symbol: .system("circle.hexagongrid")))
		}
		return result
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
		([device.category, displayName ?? ""] + levels.map { "\($0.name) \($0.nits)" } + features.map { "\($0.key) \($0.symbol)" }).joined(separator: "|")
	}

	var hasItems: Bool {
		displayName != nil || !levels.isEmpty || !features.isEmpty
	}

	/// The specs this shows, so the rows below don't repeat them. A spec that differs between two screens stays in the rows.
	var shownKeys: Set<String> {
		var keys = Set(features.map(\.key))
		keys.formUnion(Self.brightnesses.map(\.0).filter { specs[$0]?.value.number != nil })
		if displayName != nil { keys.insert("displayName") }
		return keys.filter { key in device.screens.allSatisfy { $0.specs[key]?.value == specs[key]?.value } }
	}

	var body: some View {
		if hasItems {
			DiagramPanel { zoom in
				VStack(spacing: 20) {
					screen(zoom)
					if !features.isEmpty { symbols }
				}
				.frame(maxWidth: 320 * zoom)
			}
		}
	}

	private func screen(_ zoom: CGFloat) -> some View {
		let levels = levels
		return VStack(spacing: 0) {
			ForEach(levels.indices.reversed(), id: \.self) { index in
				HStack(alignment: .firstTextBaseline) {
					Text(levels[index].name)
						.foregroundStyle(.secondary)
					Spacer(minLength: 12)
					Text("\(levels[index].nits.formatted()) \(levels[index].nits == 1 ? "nit" : "nits")")
						.fontWeight(.semibold)
						.monospacedDigit()
				}
				.font(.subheadline)
				.accessibilityElement(children: .combine)
				.padding(.bottom, gap(below: index, in: levels, zoom: zoom))
			}
			screenEdge
			if let displayName {
				Text(displayName)
					.font(.subheadline.weight(.semibold))
					.padding(.top, 8)
			}
		}
	}

	/// The screen itself, with a soft glow that's a little stronger on brighter screens.
	private var screenEdge: some View {
		let strength = min((levels.last?.nits ?? 0) / 3000, 1)
		// White light wouldn't show on a light background.
		let light: Color = colorScheme == .dark ? .white : .blue
		return Capsule()
			.frame(height: 5)
			.background {
				Capsule()
					.fill(light.opacity(0.35 + 0.25 * strength))
					.padding(.vertical, -3)
					.blur(radius: 7 + 5 * strength)
			}
			.background {
				Capsule()
					.fill(light.opacity(0.5))
					.blur(radius: 3)
			}
			.accessibilityHidden(true)
	}

	/// Heights are to one scale on every device, so a brighter screen is taller. Levels too close together to fit are pushed apart.
	private func gap(below index: Int, in levels: [Level], zoom: CGFloat) -> CGFloat {
		let below = index > 0 ? levels[index - 1].nits : 0
		let distance = (levels[index].nits - below) * 0.052 * zoom
		return max(distance - (index > 0 ? lineHeight : 0), 6)
	}

	private var symbols: some View {
		LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: features.count > 3 ? 2 : features.count), spacing: 16) {
			ForEach(features) { feature in
				VStack(spacing: 6) {
					image(feature.symbol)
						.font(.title2)
						.rotationEffect(.degrees(feature.isSideways ? 90 : 0))
						.frame(minHeight: 28)
						.accessibilityHidden(true)
					Text(feature.title)
						.font(.caption.weight(.medium))
						.multilineTextAlignment(.center)
				}
				.accessibilityElement(children: .combine)
			}
		}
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
