import SwiftUI

/// The battery with its capacity, the ways it charges on the left and how long it lasts on the right.
struct DeviceBatteryDiagram: View {
	private struct Arrow: Identifiable {
		let id: String
		let keys: [String]
		let title: String
		var detail: String?
		var symbol: HardwareSymbol?
		var isAvailable = true
		let accessibilityLabel: String
	}

	private struct Capacity {
		let keys: [String]
		let value: String
		let unit: String
		let accessibilityLabel: String
	}

	@Environment(\.dynamicTypeSize) private var typeSize
	private let capacity: Capacity?
	private let charging: [Arrow]
	private let discharging: [Arrow]

	private static let dimmed = 0.22

	init(device: Device) {
		capacity = Self.capacity(of: device.specs)
		charging = [Self.wired(device), Self.wireless(device)].compactMap(\.self)
		discharging = Self.discharge(device)
	}

	/// Charging alone isn't worth a diagram, so desktop Macs have none.
	var hasItems: Bool {
		capacity != nil || !discharging.isEmpty
	}

	/// The specs this shows, so the rows below don't repeat them.
	var shownKeys: Set<String> {
		guard hasItems else { return [] }
		return Set((charging + discharging).flatMap(\.keys) + (capacity?.keys ?? []))
	}

	var body: some View {
		if hasItems {
			DiagramPanel { zoom in
				if typeSize.isAccessibilitySize {
					VStack(spacing: 20) {
						if !charging.isEmpty {
							column(charging, colour: .green, zoom: zoom)
						}
						battery(zoom: zoom)
						if !discharging.isEmpty {
							column(discharging, colour: .secondary, zoom: zoom)
						}
					}
					.frame(maxWidth: 320 * zoom)
				} else {
					// The narrowest iPhones leave about 280 points, so only the charging side gives way.
					HStack(spacing: 3 * zoom) {
						if !charging.isEmpty {
							column(charging, colour: .green, zoom: zoom)
								.frame(maxWidth: 130 * zoom)
						}
						battery(zoom: zoom)
						if !discharging.isEmpty {
							column(discharging, colour: .secondary, zoom: zoom)
								.frame(width: 68 * zoom)
						}
					}
				}
			}
		}
	}

	private func column(_ arrows: [Arrow], colour: Color, zoom: CGFloat) -> some View {
		VStack(spacing: 10 * zoom) {
			ForEach(arrows) { arrow($0, colour: colour, zoom: zoom) }
		}
	}

	private func arrow(_ arrow: Arrow, colour: Color, zoom: CGFloat) -> some View {
		// Each side takes the taller text's height, so the line sits in the middle and lines up with the battery.
		VStack(spacing: 2) {
			ZStack(alignment: .bottom) {
				title(arrow)
				detail(arrow).hidden()
			}
			ArrowShape()
				.fill(colour)
				.frame(height: 9 * zoom)
			ZStack(alignment: .top) {
				detail(arrow)
				title(arrow).hidden()
			}
		}
		.opacity(arrow.isAvailable ? 1 : Self.dimmed)
		.accessibilityElement(children: .ignore)
		.accessibilityLabel(arrow.accessibilityLabel)
	}

	private func title(_ arrow: Arrow) -> some View {
		let text = Text(arrow.title)
		let label = switch arrow.symbol {
			case let .system(name): Text("\(Image(systemName: name)) \(text)")
			case let .custom(name): Text("\(Image(custom: name)) \(text)")
			case let .systemPair(first, second): Text("\(Image(systemName: first))\(Image(systemName: second)) \(text)")
			case nil: text
		}
		return fitted(label.font(.caption.weight(.medium)).monospacedDigit())
	}

	@ViewBuilder private func detail(_ arrow: Arrow) -> some View {
		if let detail = arrow.detail {
			fitted(Text(detail).font(.caption2).monospacedDigit().foregroundStyle(.secondary))
		}
	}

	/// Wraps, then shrinks a little, rather than cutting off.
	private func fitted(_ text: some View) -> some View {
		text
			.multilineTextAlignment(.center)
			.minimumScaleFactor(0.8)
			.fixedSize(horizontal: false, vertical: true)
	}

	/// Twice as wide as it's tall, like the battery symbol. Never part filled, which would read as a charge level.
	private func battery(zoom: CGFloat) -> some View {
		let size: CGFloat = typeSize.isAccessibilitySize ? 1.8 : 1
		let height = 53 * zoom * size
		let outline = RoundedRectangle(cornerRadius: height * 0.28, style: .continuous)
		return HStack(spacing: 1.5 * zoom) {
			VStack(spacing: 0) {
				if let capacity {
					Text(capacity.value)
						.font(.title3.bold())
						.fontDesign(.monospaced)
					Text(capacity.unit)
						.font(.caption)
						.foregroundStyle(.secondary)
				}
			}
			.lineLimit(1)
			.minimumScaleFactor(0.6)
			.padding(.horizontal, 6)
			.padding(.vertical, 4)
			.frame(width: height * 2, height: height)
			.background(.green.opacity(0.12), in: outline)
			.overlay { outline.strokeBorder(.secondary, lineWidth: 2.5) }

			UnevenRoundedRectangle(bottomTrailingRadius: 3 * zoom, topTrailingRadius: 3 * zoom)
				.fill(.secondary)
				.frame(width: height * 0.08, height: height * 0.36)
		}
		.accessibilityElement(children: .ignore)
		.accessibilityLabel(capacity?.accessibilityLabel ?? "")
		.accessibilityHidden(capacity == nil)
	}

	// MARK: Content

	/// Milliamp hours first, with watt hours after them when both are known.
	private static func capacity(of specs: [String: Spec]) -> Capacity? {
		let charge = specs["batteryCapacity"]?.value.number.map { formatted($0) }
		let energy = specs["batteryEnergy"]?.value.number.map { formatted($0) }
		if let charge {
			return Capacity(
				keys: ["batteryCapacity"] + (energy == nil ? [] : ["batteryEnergy"]),
				value: charge,
				unit: energy.map { "mAh · \($0) Wh" } ?? "mAh",
				accessibilityLabel: "Battery capacity: \(charge) milliamp hours" + (energy.map { ", \($0) watt hours" } ?? "")
			)
		}
		return energy.map {
			Capacity(keys: ["batteryEnergy"], value: $0, unit: "Wh", accessibilityLabel: "Battery capacity: \($0) watt hours")
		}
	}

	/// The fastest time Apple quotes over a cable, or just the connector when it quotes none.
	private static func wired(_ device: Device) -> Arrow? {
		if device.category == "airpods", let cases = device.chargingCases {
			return caseWired(cases)
		}
		let specs = device.specs
		let port = specs["port"]?.value.string
		let chargingPort = specs["chargingPort"]?.value.string
		let chargingConnectors = specs["chargingConnector"]?.value.strings ?? []
		let hasMagSafe = device.category == "mac" && specs["magSafePort"]?.value.bool == true
		let connectors = chargingConnectors.isEmpty
			? [port ?? chargingPort ?? (hasMagSafe ? "MagSafe" : nil)].compactMap(\.self)
			: chargingConnectors
		let connectorSymbol = connectors.first.map { symbol(forConnector: $0) }

		let adapter = specs["fastChargeAdapter"]?.value.number
		let adapterText = adapter.map { "\(formatted($0)) W or higher" }
		let spokenAdapter = adapter.map { ", \(formatted($0)) watts or higher" } ?? ""

		let times = [(key: "fastChargeTime", level: "50%"), (key: "fastChargeTo80", level: "80%")]
		for time in times {
			guard let minutes = specs[time.key]?.value.number else { continue }
			return Arrow(
				id: "wired",
				keys: [time.key] + (adapter == nil ? [] : ["fastChargeAdapter"]),
				title: "\(time.level) in \(formatted(minutes)) min",
				detail: adapterText,
				symbol: connectorSymbol ?? .system("bolt.fill"),
				accessibilityLabel: "Wired charging: \(time.level) in \(formatted(minutes)) minutes\(spokenAdapter)"
			)
		}
		if adapter != nil {
			return Arrow(
				id: "wired",
				keys: ["fastChargeAdapter"],
				title: "Fast Charge",
				detail: adapterText,
				symbol: connectorSymbol ?? .system("bolt.fill"),
				accessibilityLabel: "Wired charging: fast charge\(spokenAdapter)"
			)
		}
		guard !connectors.isEmpty else { return nil }
		let title = connectors.joined(separator: " or ")
		let included = chargingConnectors.isEmpty ? nil : includedAdapter(device)
		let spokenIncluded = included.map { ", \(formatted($0)) watt adapter included" } ?? ""
		let keys = if !chargingConnectors.isEmpty {
			["chargingConnector"]
		} else if port == nil, chargingPort != nil {
			// Only the charging port's row belongs to this section.
			["chargingPort"]
		} else {
			[String]()
		}
		return Arrow(
			id: "wired",
			keys: keys,
			title: title,
			detail: included.map { "\(formatted($0)) W adapter" },
			symbol: connectorSymbol,
			accessibilityLabel: "Wired charging: \(title)\(spokenIncluded)"
		)
	}

	private static func symbol(forConnector connector: String) -> HardwareSymbol {
		switch connector {
			// FireWire has its own symbol, which the port symbols don't cover.
			case "FireWire": .custom("firewire")
			// Apple Watch's magnetic charger has no symbol of its own.
			case "Magnetic Charger": .system("bolt.fill")
			default: Device.portSymbol(for: connector)
		}
	}

	/// A MacBook's adapter, only when every configuration includes the same single one.
	private static func includedAdapter(_ device: Device) -> Double? {
		guard device.category == "mac", let configurations = device.configurations else { return nil }
		let adapters = configurations.map { $0.specs["powerAdapter"]?.value.numbers ?? [] }
		guard let first = adapters.first, first.count == 1, adapters.allSatisfy({ $0 == first }) else { return nil }
		return first[0]
	}

	/// The ports across every case these AirPods have been sold with.
	private static func caseWired(_ cases: [SpecGroup]) -> Arrow? {
		var connectors: [String] = []
		for connector in cases.compactMap({ $0.specs["chargingCaseConnector"]?.value.string }) where !connectors.contains(connector) {
			connectors.append(connector)
		}
		guard let first = connectors.first else { return nil }
		let title = connectors.joined(separator: " or ")
		return Arrow(
			id: "wired",
			keys: [],
			title: title,
			symbol: connectors.count == 1 ? symbol(forConnector: first) : .system("bolt.fill"),
			accessibilityLabel: "Wired charging of the case: \(title)"
		)
	}

	/// MagSafe when any case has it, otherwise Qi. Apple gives no wattage for either.
	private static func caseWireless(_ cases: [SpecGroup]) -> Arrow? {
		let standards = [(key: "chargingCaseMagSafe", title: "MagSafe", symbol: "magsafe.charger"), (key: "chargingCaseQi", title: "Qi", symbol: "wirelesscharging")]
		for standard in standards {
			let count = cases.count { $0.specs[standard.key]?.value.bool == true }
			guard count > 0 else { continue }
			let depends = count < cases.count
			return Arrow(
				id: "wireless",
				keys: [],
				title: standard.title,
				detail: depends ? "Depends on case" : nil,
				symbol: .custom(standard.symbol),
				accessibilityLabel: "Wireless charging of the case: \(standard.title)\(depends ? ", depends on the case" : "")"
			)
		}
		// Dimmed only when every case is known to have neither.
		guard !cases.isEmpty, cases.allSatisfy({ group in standards.allSatisfy { group.specs[$0.key]?.value.bool == false } }) else { return nil }
		return noWireless(keys: [])
	}

	private static func noWireless(keys: [String]) -> Arrow {
		Arrow(
			id: "wireless",
			keys: keys,
			title: "No Wireless",
			symbol: .custom("wirelesscharging"),
			isAvailable: false,
			accessibilityLabel: "Wireless charging: none"
		)
	}

	private static func wireless(_ device: Device) -> Arrow? {
		if device.category == "airpods", let cases = device.chargingCases {
			return caseWireless(cases)
		}
		guard device.category == "iphone",
		      let value = device.specs["wirelessCharging"]?.value,
		      let charging = WirelessCharging(value)
		else { return nil }
		guard charging.standard != .none, let speed = charging.speed else {
			return noWireless(keys: ["wirelessCharging"])
		}
		let title = charging.standard.title
		return Arrow(
			id: "wireless",
			keys: ["wirelessCharging"],
			title: title,
			detail: "\(formatted(speed)) W",
			symbol: .custom(charging.standard.hasMagSafe ? "magsafe.charger" : "wirelesscharging"),
			accessibilityLabel: "Wireless charging: \(title), \(formatted(speed)) watts"
		)
	}

	private static func discharge(_ device: Device) -> [Arrow] {
		let specs = device.specs
		func arrow(_ key: String, _ title: String, spoken: String) -> Arrow? {
			guard let hours = specs[key]?.value.number else { return nil }
			let duration = "\(formatted(hours)) \(hours == 1 ? "hour" : "hours")"
			return Arrow(id: key, keys: [key], title: duration, detail: title, accessibilityLabel: "\(spoken): \(duration)")
		}

		let arrows: [Arrow?] = switch device.category {
			case "iphone":
				if specs["videoPlaybackOuter"]?.value.number != nil {
					[
						arrow("videoPlayback", "Inner Display", spoken: "Video playback on the inner display"),
						arrow("videoPlaybackOuter", "Outer Display", spoken: "Video playback on the outer display"),
					]
				} else {
					[arrow("videoPlayback", "Video", spoken: "Video playback")]
				}
			case "ipad":
				[
					arrow("videoPlayback", "Video or Wi-Fi", spoken: "Video playback or web browsing on Wi-Fi"),
					arrow("webBrowsingCellular", "Mobile Data", spoken: "Web browsing on mobile data"),
				]
			case "mac":
				[
					arrow("videoPlayback", "Video", spoken: "Video playback"),
					arrow("wirelessWeb", "Web", spoken: "Wireless web"),
				]
			case "watch":
				[
					arrow("batteryLife", "Normal Use", spoken: "Battery life in normal use"),
					arrow("batteryLifeLowPower", "Low Power", spoken: "Battery life in Low Power Mode"),
				]
			case "airpods":
				[arrow("listeningTime", "Listening", spoken: "Listening time")]
			case "ipod":
				[
					arrow("audioPlayback", "Audio", spoken: "Audio playback"),
					arrow("videoPlayback", "Video", spoken: "Video playback"),
				]
			case "vision":
				[arrow("videoPlayback", "Video", spoken: "Video playback")]
			default:
				[]
		}
		return arrows.compactMap(\.self)
	}

	private static func formatted(_ number: Double) -> String {
		number.formatted(.number.precision(.fractionLength(0 ... 2)))
	}
}

/// A horizontal line with a head, pointing right.
private struct ArrowShape: Shape {
	func path(in rect: CGRect) -> Path {
		let head = rect.height
		var path = Path()
		path.addRoundedRect(
			in: CGRect(x: rect.minX, y: rect.midY - 1, width: max(rect.width - head / 2, 0), height: 2),
			cornerSize: CGSize(width: 1, height: 1)
		)
		path.move(to: CGPoint(x: rect.maxX - head, y: rect.minY))
		path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
		path.addLine(to: CGPoint(x: rect.maxX - head, y: rect.maxY))
		path.closeSubpath()
		return path
	}
}

#Preview {
	@Previewable @Environment(\.catalogue) var catalogue
	ScrollView {
		VStack(spacing: 16) {
			ForEach(["iphone-17-pro", "iphone-8", "ipad-mini-3", "airpods-pro-1st-generation", "apple-watch-series-6-44mm", "apple-vision-pro-m5", "macbook-12-inch-2017", "macbook-pro-14-inch-proled-xdr-m5-max", "apple-watch-ultra-3"], id: \.self) { id in
				if let device = catalogue.device(id) { DeviceBatteryDiagram(device: device) }
			}
		}
		.padding()
	}
}
