import SwiftUI

/// Either a native SF Symbol or a custom symbolset bundled in `Special/Bundled.xcassets/Symbols`.
enum HardwareSymbol: Hashable {
	case system(String)
	case custom(String)
	case systemPair(String, String)
}

/// One physical port or button item with its symbol and optional detail line (such as HDMI output or Thunderbolt version).
struct HardwareSymbolItem: Identifiable, Hashable {
	let id: String
	let title: String
	var detail: String?
	let symbol: HardwareSymbol
}

/// Builds unified arrays of ports and physical buttons/controls for a `Device`, each paired with its symbol.
extension Device {
	/// Every physical port on the device, consolidated into a single array.
	var portItems: [HardwareSymbolItem] {
		var items: [HardwareSymbolItem] = []

		if let port = specs["port"]?.value.string, !port.isEmpty {
			items.append(HardwareSymbolItem(id: "port.\(port)", title: CatalogueTranslation.text(port), symbol: Self.portSymbol(for: port)))
		}
		if let charging = specs["chargingPort"]?.value.string, !charging.isEmpty {
			items.append(HardwareSymbolItem(id: "charging.\(charging)", title: CatalogueTranslation.text(charging), symbol: Self.portSymbol(for: charging)))
		}
		if let tb = specs["thunderboltPorts"]?.value.number, tb > 0 {
			let count = Int(tb)
			let version = specs["thunderboltVersion"]?.value.string
			let name = (version != nil && version != "None") ? version! : "Thunderbolt"
			let label = count == 1 ? name : "\(count)× \(name)"
			items.append(HardwareSymbolItem(id: "tb", title: label, symbol: .custom("thunderbolt")))
		}
		if let usbc = specs["usbCPorts"]?.value.number, usbc > 0 {
			let count = Int(usbc)
			let label = count == 1 ? "USB-C" : "\(count)× USB-C"
			items.append(HardwareSymbolItem(id: "usbc", title: label, symbol: .custom("port.usb.c")))
		}
		if let usba = specs["usbAPorts"]?.value.number, usba > 0 {
			let count = Int(usba)
			let label = count == 1 ? "USB-A" : "\(count)× USB-A"
			items.append(HardwareSymbolItem(id: "usba", title: label, symbol: .custom("port.usb.a")))
		}
		if specs["magSafePort"]?.value.bool == true {
			items.append(HardwareSymbolItem(id: "magsafe", title: "MagSafe", symbol: .custom("magsafe.cable.connector")))
		}
		if let hdmiVersion = specs["hdmiVersion"]?.value.string, !hdmiVersion.isEmpty {
			let maxOut = specs["hdmiMax"]?.value.string
			items.append(HardwareSymbolItem(id: "hdmiVersion", title: hdmiVersion, detail: maxOut.map(CatalogueTranslation.text), symbol: .custom("port.hdmi")))
		} else if specs["hdmi"]?.value.bool == true {
			let maxOut = specs["hdmiMax"]?.value.string
			items.append(HardwareSymbolItem(id: "hdmi", title: "HDMI", detail: maxOut.map(CatalogueTranslation.text), symbol: .custom("port.hdmi")))
		}
		if specs["sdCard"]?.value.bool == true {
			items.append(HardwareSymbolItem(id: "sdCard", title: "SDXC Card Slot", symbol: .system("sdcard")))
		}
		if specs["headphoneJack"]?.value.bool == true {
			items.append(HardwareSymbolItem(id: "headphoneJack", title: "3.5mm Headphone Jack", symbol: .system("audio.jack.stereo")))
		}
		if let ethernets = specs["ethernet"]?.value.strings, !ethernets.isEmpty {
			for eth in ethernets {
				items.append(HardwareSymbolItem(id: "eth.\(eth)", title: CatalogueTranslation.text(eth), symbol: .custom("port.ethernet")))
			}
		}

		return items
	}

	/// Every physical button, switch or control on the device.
	var buttonItems: [HardwareSymbolItem] {
		let raw = (specs["buttons"]?.value.strings ?? []) + (specs["controls"]?.value.strings ?? [])
		var seen = Set<String>()
		return raw.filter { seen.insert($0).inserted }.map { name in
			HardwareSymbolItem(id: name, title: CatalogueTranslation.text(name), symbol: Self.buttonSymbol(for: name, category: category))
		}
	}

	static func portSymbol(for port: String) -> HardwareSymbol {
		let lower = port.lowercased()
		if lower.contains("thunderbolt") { return .custom("thunderbolt") }
		if lower.contains("usb-c") { return .custom("port.usb.c") }
		if lower.contains("usb-a") { return .custom("port.usb.a") }
		if lower.contains("lightning") { return .custom("port.lightning") }
		if lower.contains("30-pin") { return .system("rectangle.dock") }
		if lower.contains("hdmi") { return .custom("port.hdmi") }
		if lower.contains("sd") { return .system("sdcard") }
		if lower.contains("magsafe") { return .custom("magsafe.cable.connector") }
		if lower.contains("headphone") { return .system("audio.jack.stereo") }
		if lower.contains("ethernet") { return .custom("port.ethernet") }
		return .custom("usb")
	}

	static func buttonSymbol(for button: String, category: String) -> HardwareSymbol {
		let lower = button.lowercased()
		if lower.contains("menu button") { return .system("list.bullet") }
		if lower.contains("centre button") { return .system("smallcircle.filled.circle") }
		if lower.contains("play/pause") { return .system("playpause") }
		if lower.contains("previous button") { return .system("backward.end") }
		if lower.contains("next button") { return .system("forward.end") }
		if lower.contains("hold switch") { return .system("lock") }
		if lower.contains("power switch") { return .system("power") }
		if lower.contains("voiceover") { return .system("voiceover") }
		if lower.contains("volume") { return .systemPair("speaker.minus", "speaker.plus") }
		if lower.contains("action") {
			return category == "watch"
				? .custom("applewatch.action.button.arrow.right")
				: .custom("iphone.action.button.arrow.right")
		}
		if lower.contains("camera control") { return .custom("iphone.camera.button") }
		if lower.contains("ring/silent") || lower.contains("side switch") { return .custom("switch") }
		if lower.contains("home") { return .system("iphone.gen1.crop.homebutton.circle") }
		if lower.contains("digital crown") { return .system("digitalcrown") }
		if lower.contains("side button") {
			return category == "watch"
				? .custom("applewatch.side.button.arrow.left")
				: .custom("iphone.side.button.arrow.left")
		}
		if lower.contains("top button") {
			return category == "vision"
				? .custom("vision.pro.button.arrow.down")
				: .custom("ipad.top.button.arrow.down")
		}
		if lower.contains("double-tap") { return .system("circle.circle") }
		if lower.contains("force sensor") { return .system("hand.point.up.left") }
		if lower.contains("listening mode") { return .custom("person.open.fill") }
		if lower.contains("touch") { return .system("hand.tap") }
		return .system("button.horizontal")
	}
}

/// Compact grid of symbol-labelled pills for ports or physical buttons.
struct HardwareSymbolList: View {
	let title: String
	let items: [HardwareSymbolItem]

	var body: some View {
		if !items.isEmpty {
			VStack(alignment: .leading, spacing: 8) {
				Text(title)
					.font(.subheadline)
					.foregroundStyle(.secondary)
				LazyVGrid(columns: [GridItem(.adaptive(minimum: 155), spacing: 8)], alignment: .leading, spacing: 8) {
					ForEach(items) { item in
						HStack(spacing: 8) {
							symbolView(item.symbol)
								.foregroundStyle(.secondary)
								.frame(minWidth: 20)
							VStack(alignment: .leading, spacing: 1) {
								Text(item.title)
									.font(.caption.weight(.medium))
									.lineLimit(1)
								if let detail = item.detail {
									Text(detail)
										.font(.caption2)
										.foregroundStyle(.secondary)
										.lineLimit(1)
								}
							}
							Spacer(minLength: 0)
						}
						.padding(.horizontal, 10)
						.padding(.vertical, 8)
						.background(.quaternary.opacity(0.45), in: .rect(cornerRadius: 10, style: .continuous))
					}
				}
			}
		}
	}

	@ViewBuilder private func symbolView(_ symbol: HardwareSymbol) -> some View {
		switch symbol {
			case let .system(name):
				Image(systemName: name)
					.imageScale(.small)
			case let .custom(name):
				Image(custom: name)
					.imageScale(.small)
			case let .systemPair(first, second):
				HStack(spacing: 2) {
					Image(systemName: first)
						.imageScale(.small)
					Image(systemName: second)
						.imageScale(.small)
				}
		}
	}
}
