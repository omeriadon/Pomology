import Defaults
import SwiftUI

/// Symbols for a device's connectivity capabilities, or an accessory's features, grouped and dimmed when a model doesn't support them.
struct DeviceConnectivityFeatures: View {
	struct Feature: Identifiable {
		let id: String
		let keys: [String]
		let title: String
		var detail: String?
		let symbol: HardwareSymbol
		let isAvailable: Bool
		var accessibilityValue: String?
		var addition: Addition?
		/// The page this opens, such as a chip's.
		var route: Route?
	}

	/// Something no symbol has, drawn on one.
	enum Addition {
		/// An Apple Pencil lying along the top edge of an iPad.
		case pencilOnTop
		/// The three contacts of the Smart Connector, by an iPad's long edge.
		case smartConnector
	}

	@Environment(\.dynamicTypeSize) private var typeSize
	private let groups: [[Feature]]

	private static let dimmed = 0.22

	init(groups: [[Feature]]) {
		self.groups = groups
	}

	init(device: Device) {
		groups = Self.deviceGroups(for: device)
	}

	init(part: Part, units: UnitSystem = Defaults[.units]) {
		groups = Self.partGroups(for: part, units: units)
	}

	var hasItems: Bool {
		!groups.isEmpty
	}

	/// The specs this shows, so the rows below don't repeat them.
	var shownKeys: Set<String> {
		Set(groups.joined().flatMap(\.keys))
	}

	var body: some View {
		if hasItems {
			DiagramPanel { zoom in
				VStack(spacing: 18) {
					ForEach(Array(groups.enumerated()), id: \.offset) { index, features in
						if index > 0 { Divider() }
						symbols(features, zoom: zoom)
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
						Group {
							if let route = feature.route {
								RouteLink(route: route) {
									symbol(feature, isSmall: perRow > 3).contentShape(.rect)
								}
							} else {
								symbol(feature, isSmall: perRow > 3)
							}
						}
						.frame(maxWidth: 320 * zoom / CGFloat(perRow))
					}
				}
			}
		}
	}

	private func symbol(_ feature: Feature, isSmall: Bool) -> some View {
		VStack(spacing: 6) {
			image(feature.symbol)
				.overlay {
					switch feature.addition {
						case .pencilOnTop: PencilOnTop()
						case .smartConnector: SmartConnectorDots()
						case nil: EmptyView()
					}
				}
				.font(.title2)
				.frame(minHeight: 28)
				.accessibilityHidden(true)
			VStack(spacing: 2) {
				Text(feature.title)
					.font((isSmall ? Font.caption2 : .caption).weight(.medium))
					.multilineTextAlignment(.center)
				if let detail = feature.detail {
					Text(detail)
						.font(.caption2)
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.center)
						.lineLimit(2)
				}
			}
		}
		.opacity(feature.isAvailable ? 1 : Self.dimmed)
		.accessibilityElement(children: .combine)
		.accessibilityValue(feature.accessibilityValue ?? (feature.isAvailable ? "Yes" : "No"))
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

	// MARK: Device features

	private static func deviceGroups(for device: Device) -> [[Feature]] {
		let specs = device.specs
		switch device.category {
			case "iphone":
				return [
					[wifi(specs), bluetooth(specs), thread(specs)],
					[cellular(specs), sim(specs), usbSpeed(specs)],
				]
			case "ipad":
				return [
					[wifi(specs), bluetooth(specs), thread(specs)],
					[cellular(specs), sim(specs)],
					[usbSpeed(specs), externalDisplays(specs), fullExternalDisplay(specs)],
				]
			case "mac":
				let hasThunderbolt = (specs["thunderboltPorts"]?.value.number ?? 0) > 0
				let hasNonThunderboltUSB = (specs["usbCPorts"]?.value.number ?? 0) > 0 || (specs["usbAPorts"]?.value.number ?? 0) > 0
				var wired: [Feature] = []
				if !hasThunderbolt || hasNonThunderboltUSB {
					wired.append(usbSpeed(specs))
				}
				wired.append(externalDisplays(specs))
				return [
					[wifi(specs), bluetooth(specs), thread(specs)],
					wired,
				]
			case "watch":
				return [
					[wifi(specs), bluetooth(specs)],
					[cellular(specs), sim(specs), gps(specs)],
				]
			case "airpods":
				return [
					[bluetooth(specs), findMyNetwork(specs)],
				]
			case "homepod", "appletv", "homeview":
				return [
					[wifi(specs), bluetooth(specs), thread(specs)],
				]
			case "vision":
				return [
					[wifi(specs), bluetooth(specs)],
				]
			case "ipod":
				return [
					[wifi(specs), bluetooth(specs), port(specs)],
				]
			default:
				return []
		}
	}

	// MARK: Part features

	private static func partGroups(for part: Part, units: UnitSystem) -> [[Feature]] {
		let specs = part.specs
		if part.type == .pencil { return pencilGroups(specs) }
		if part.type == .keyboard { return keyboardGroups(specs, units: units) }
		var items: [Feature] = []

		let charging = part.type == .accessory ? specs["accessoryCharging"]?.value.string : nil
		if let connection = specs["accessoryConnection"]?.value.string {
			// Something that connects and charges over the one USB cable gets one tile for both.
			let isShared = charging == connection
			items.append(Feature(
				id: "accessoryConnection",
				keys: isShared ? ["accessoryConnection", "accessoryCharging"] : ["accessoryConnection"],
				title: connection == "Infrared" ? "Infrared" : CatalogueTranslation.text(connection).replacing(" ", with: "\n"),
				detail: isShared ? String(localized: "Data & Power") : nil,
				symbol: connectionSymbol(connection),
				isAvailable: true,
				accessibilityValue: CatalogueTranslation.text(connection)
			))
		}

		if let charging, charging != specs["accessoryConnection"]?.value.string {
			items.append(Feature(
				id: "accessoryCharging",
				keys: ["accessoryCharging"],
				title: String(localized: "Charging"),
				detail: CatalogueTranslation.text(charging),
				symbol: charging == "AA Batteries" ? .system("minus.plus.batteryblock") : Device.portSymbol(for: charging),
				isAvailable: true,
				accessibilityValue: CatalogueTranslation.text(charging)
			))
		}

		if let bluetooth = specs["airtagBluetooth"]?.value.string {
			items.append(Feature(
				id: "airtagBluetooth",
				keys: ["airtagBluetooth"],
				title: "Bluetooth",
				symbol: .custom("bluetooth"),
				isAvailable: true,
				accessibilityValue: CatalogueTranslation.text(bluetooth)
			))
		}

		if let precision = specs["airtagPrecisionFinding"]?.value.bool {
			items.append(Feature(
				id: "airtagPrecisionFinding",
				keys: ["airtagPrecisionFinding"],
				title: "Precision\nFinding",
				symbol: .system("location.north.line"),
				isAvailable: precision
			))
		}

		if let nfc = specs["airtagNFC"]?.value.bool {
			items.append(Feature(
				id: "airtagNFC",
				keys: ["airtagNFC"],
				title: "NFC",
				symbol: .custom("nfc"),
				isAvailable: nfc
			))
		}

		return items.isEmpty ? [] : [items]
	}

	private static func connectionSymbol(_ connection: String) -> HardwareSymbol {
		if connection == "Infrared" { return .system("dot.radiowaves.forward") }
		if connection.contains("Bluetooth") { return .custom("bluetooth") }
		if connection.contains("Wi-Fi") { return .system("wifi") }
		if connection == "Mains power" { return .system("powerplug") }
		if connection == "Magnetic charger" { return .system("cable.connector") }
		return Device.portSymbol(for: connection)
	}

	private static func keyboardGroups(_ specs: [String: Spec], units: UnitSystem) -> [[Feature]] {
		/// An unknown value has no tile, so it's never shown as "No".
		func feature(_ key: String, _ title: String, _ symbol: HardwareSymbol) -> Feature? {
			specs[key]?.value.bool.map { Feature(id: key, keys: [key], title: title, symbol: symbol, isAvailable: $0) }
		}
		func value(_ key: String, _ title: String, _ detail: String, _ symbol: HardwareSymbol, addition: Addition? = nil) -> Feature {
			Feature(id: key, keys: [key], title: title, detail: detail, symbol: symbol, isAvailable: true, accessibilityValue: detail, addition: addition)
		}
		let features = [
			feature("trackpad", String(localized: "Trackpad"), .system("rectangle.and.hand.point.up.left")),
			feature("trackpadHaptics", String(localized: "Haptic Trackpad"), .system("water.waves")),
			feature("functionRow", String(localized: "Function Row"), .system("inset.filled.topthird.rectangle")),
			feature("backlitKeys", String(localized: "Backlit Keys"), .system("light.max")),
			feature("passThroughCharging", String(localized: "Pass-Through Charging"), .system("bolt")),
			feature("keyboardDetachable", String(localized: "Detachable Keyboard"), .system("rectangle.split.1x2")),
		].compactMap(\.self)

		var fit: [Feature] = []
		if let size = specs["keyboardScreenSize"]?.value.number {
			fit.append(value("keyboardScreenSize", String(localized: "iPad Size"), units.text(size, unit: "in"), .system("ipad.landscape")))
		}
		if let connection = specs["keyboardConnection"]?.value.string {
			let isSmartConnector = connection == "Smart Connector"
			fit.append(value(
				"keyboardConnection", String(localized: "Connects With"), CatalogueTranslation.text(connection),
				isSmartConnector ? .system("ipad.landscape") : connectionSymbol(connection),
				addition: isSmartConnector ? .smartConnector : nil
			))
		}
		if let travel = specs["keyTravel"]?.value.number {
			fit.append(value("keyTravel", String(localized: "Key Travel"), units.text(travel, unit: "mm"), .system("arrow.down.to.line")))
		}
		return [features, fit].filter { !$0.isEmpty }
	}

	private static func pencilGroups(_ specs: [String: Spec]) -> [[Feature]] {
		func feature(_ key: String, _ title: String, _ symbol: HardwareSymbol, hasPencilOnTop: Bool = false) -> Feature {
			Feature(id: key, keys: [key], title: title, symbol: symbol, isAvailable: specs[key]?.value.bool == true, addition: hasPencilOnTop ? .pencilOnTop : nil)
		}
		var attachment = [
			feature("magneticAttachment", String(localized: "Attaches Magnetically"), .system("ipad.landscape"), hasPencilOnTop: true),
		]
		if let charging = specs["pencilCharging"]?.value.string {
			attachment.append(Feature(
				id: "pencilCharging",
				keys: ["pencilCharging"],
				title: String(localized: "Pairing & Charging"),
				detail: CatalogueTranslation.text(charging),
				symbol: charging == "Wireless" ? .custom("wirelesscharging") : Device.portSymbol(for: charging),
				isAvailable: true,
				accessibilityValue: CatalogueTranslation.text(charging)
			))
		}
		return [
			[
				feature("pressureSensitivity", String(localized: "Pressure Sensitivity"), .system("scribble.variable")),
				feature("tiltSensitivity", String(localized: "Tilt Sensitivity"), .system("angle")),
				feature("hover", String(localized: "Hover"), .system("applepencil.hover")),
				feature("doubleTap", String(localized: "Double-Tap"), .system("applepencil.doubletap")),
				feature("squeeze", String(localized: "Squeeze"), .system("applepencil.squeeze")),
				feature("barrelRoll", String(localized: "Barrel Roll"), .system("arrow.trianglehead.clockwise.rotate.90")),
				feature("hapticFeedback", String(localized: "Haptic Feedback"), .system("water.waves")),
				feature("findMy", String(localized: "Find My"), .custom("findmy")),
			],
			attachment,
		]
	}

	// MARK: Individual device tiles

	private static func wifi(_ specs: [String: Spec]) -> Feature {
		let value = specs["wifi"]?.value.string
		let title = if value == "Wi-Fi 802.11b/g" {
			"Wi-Fi\n802.11b/g"
		} else {
			value.map(CatalogueTranslation.text) ?? "Wi-Fi"
		}
		return Feature(
			id: "wifi",
			keys: ["wifi"],
			title: title,
			symbol: .system("wifi"),
			isAvailable: value != nil,
			accessibilityValue: value.map(CatalogueTranslation.text) ?? "No"
		)
	}

	private static func bluetooth(_ specs: [String: Spec]) -> Feature {
		let version = specs["bluetooth"]?.value.number
		let formatted = version.map { String(format: "%.1f", $0) }
		return Feature(
			id: "bluetooth",
			keys: ["bluetooth"],
			title: formatted.map { "Bluetooth\n\($0)" } ?? "Bluetooth",
			symbol: .custom("bluetooth"),
			isAvailable: version != nil,
			accessibilityValue: formatted.map { "Bluetooth \($0)" } ?? "No"
		)
	}

	private static func thread(_ specs: [String: Spec]) -> Feature {
		Feature(
			id: "thread",
			keys: ["thread"],
			title: "Thread",
			symbol: .system("matter.logo"),
			isAvailable: specs["thread"]?.value.bool == true
		)
	}

	private static func findMyNetwork(_ specs: [String: Spec]) -> Feature {
		Feature(
			id: "findMyNetwork",
			keys: ["findMyNetwork"],
			title: "Find My\nNetwork",
			symbol: .custom("findmy"),
			isAvailable: specs["findMyNetwork"]?.value.bool == true
		)
	}

	private static func cellular(_ specs: [String: Spec]) -> Feature {
		let value = specs["cellular"]?.value.string
		let isAvailable = value != nil && value != "None"
		let title: String = if let value, isAvailable {
			if value.contains("5G") {
				if value.contains("mmWave") {
					"5G\nmmWave"
				} else if value.contains("RedCap") {
					"5G\nRedCap"
				} else {
					"5G"
				}
			} else if value.contains("LTE") {
				value.contains("Gigabit") ? "Gigabit\nLTE" : "4G LTE"
			} else if value.contains("UMTS") || value.contains("HSPA") || value.contains("HSDPA") {
				"3G"
			} else if value.contains("EDGE") {
				"EDGE"
			} else {
				"Cellular"
			}
		} else {
			"Cellular"
		}
		return Feature(
			id: "cellular",
			keys: ["cellular"],
			title: title,
			symbol: .system("cellularbars"),
			isAvailable: isAvailable,
			accessibilityValue: isAvailable ? value.map(CatalogueTranslation.text) : "No"
		)
	}

	private static func sim(_ specs: [String: Spec]) -> Feature {
		let sims = specs["sim"]?.value.strings ?? []
		let isAvailable = !sims.isEmpty
		let symbol: HardwareSymbol = sims == ["eSIM"] ? .system("esim") : .system("simcard")
		let title = isAvailable ? sims.map(CatalogueTranslation.text).joined(separator: "\n") : "SIM"
		return Feature(
			id: "sim",
			keys: ["sim"],
			title: title,
			symbol: symbol,
			isAvailable: isAvailable,
			accessibilityValue: isAvailable ? sims.map(CatalogueTranslation.text).joined(separator: ", ") : "No"
		)
	}

	private static func gps(_ specs: [String: Spec]) -> Feature {
		let value = specs["gps"]?.value.string
		let isAvailable = value != nil && value != "None"
		let title = switch value {
			case "L1 and L5": "GPS\nL1 & L5"
			case "L1": "GPS\nL1"
			default: "GPS"
		}
		return Feature(
			id: "gps",
			keys: ["gps"],
			title: title,
			symbol: .system("globe.asia.australia"),
			isAvailable: isAvailable,
			accessibilityValue: isAvailable ? value.map(CatalogueTranslation.text) : "No"
		)
	}

	private static func usbSpeed(_ specs: [String: Spec]) -> Feature {
		let speed = specs["usbSpeed"]?.value.number
		let title: String = if let speed {
			speed == 0.48 ? "USB\n480 Mbps" : "USB\n\(speed.formatted()) Gbps"
		} else {
			"USB"
		}
		return Feature(
			id: "usbSpeed",
			keys: ["usbSpeed"],
			title: title,
			symbol: .custom("usb"),
			isAvailable: speed != nil,
			accessibilityValue: speed.map { $0 == 0.48 ? "480 Mbps" : "\($0.formatted()) Gbps" } ?? "No"
		)
	}

	private static func port(_ specs: [String: Spec]) -> Feature {
		let value = specs["port"]?.value.string
		return Feature(
			id: "port",
			keys: ["port"],
			title: value.map(CatalogueTranslation.text) ?? "Port",
			symbol: value.map { Device.portSymbol(for: $0) } ?? .system("cable.connector"),
			isAvailable: value != nil,
			accessibilityValue: value.map(CatalogueTranslation.text) ?? "No"
		)
	}

	private static func externalDisplays(_ specs: [String: Spec]) -> Feature {
		let count = specs["externalDisplays"]?.value.number.map(Int.init)
		let resolution = specs["externalDisplayMax"]?.value.string
		let isAvailable = (count ?? 0) > 0
		let title: String = if let count, count > 0 {
			count == 1 ? "1 External\nDisplay" : "\(count) External\nDisplays"
		} else {
			"External\nDisplays"
		}
		let accessibility = if let count, count > 0 {
			if let resolution {
				"\(count), up to \(CatalogueTranslation.text(resolution))"
			} else {
				"\(count)"
			}
		} else {
			"No"
		}
		return Feature(
			id: "externalDisplays",
			keys: ["externalDisplays", "externalDisplayMax"],
			title: title,
			detail: isAvailable ? resolution.map(CatalogueTranslation.text) : nil,
			symbol: .system("display"),
			isAvailable: isAvailable,
			accessibilityValue: accessibility
		)
	}

	private static func fullExternalDisplay(_ specs: [String: Spec]) -> Feature {
		Feature(
			id: "fullExternalDisplay",
			keys: ["fullExternalDisplay"],
			title: "Full External\nDisplay",
			symbol: .system("display"),
			isAvailable: specs["fullExternalDisplay"]?.value.bool == true
		)
	}
}

/// A capsule just above an iPad symbol, sized from the symbol so it keeps its proportions with larger text.
private struct PencilOnTop: View {
	var body: some View {
		GeometryReader { proxy in
			let width = proxy.size.width
			Capsule()
				.frame(width: width * 0.6, height: width * 0.07)
				.position(x: width / 2, y: -width * 0.05)
		}
	}
}

/// Three dots just below an iPad symbol, sized from the symbol like `PencilOnTop`.
private struct SmartConnectorDots: View {
	var body: some View {
		GeometryReader { proxy in
			let width = proxy.size.width
			HStack(spacing: width * 0.07) {
				ForEach(0 ..< 3, id: \.self) { _ in
					Circle().frame(width: width * 0.09, height: width * 0.09)
				}
			}
			.position(x: width / 2, y: proxy.size.height + width * 0.06)
		}
	}
}

#Preview("Keyboards and accessories") {
	@Previewable @Environment(\.catalogue) var catalogue
	ScrollView {
		VStack(spacing: 16) {
			ForEach(["magic-keyboard-for-ipad-pro-13-inch-m4", "smart-keyboard-for-ipad-9-7-inch", "magic-keyboard-usb-c", "apple-mouse", "magic-mouse"], id: \.self) { id in
				if let part = catalogue.parts[id] {
					Text(part.name)
					DeviceConnectivityFeatures(part: part)
				}
			}
		}
		.padding()
	}
}

#Preview("Apple Pencils") {
	@Previewable @Environment(\.catalogue) var catalogue
	ScrollView {
		VStack(spacing: 16) {
			ForEach(catalogue.parts(.pencil)) { DeviceConnectivityFeatures(part: $0) }
		}
		.padding()
	}
}

#Preview {
	@Previewable @Environment(\.catalogue) var catalogue
	ScrollView {
		VStack(spacing: 16) {
			ForEach(["iphone-17-pro", "iphone-12", "ipad-pro-11-inch-m5", "macbook-pro-14-inch-m5", "apple-watch-ultra-3"], id: \.self) { id in
				if let device = catalogue.device(id) { DeviceConnectivityFeatures(device: device) }
			}
		}
		.padding()
	}
}
