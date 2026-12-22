import SwiftUI

/// A device's buttons and ports, each labelled where it sits on a drawing of the device.
/// Every port gets its own label rather than one label counting them ("3×").
struct DeviceHardwareDiagram: View {
	let device: Device

	var hasItems: Bool {
		!device.portItems.isEmpty || !device.buttonItems.isEmpty
	}

	var body: some View {
		if hasItems {
			DiagramPanel { zoom in
				diagram(zoom: zoom)
			}
		}
	}

	@ViewBuilder private func diagram(zoom: CGFloat) -> some View {
		switch device.category {
			case "iphone", "ipad": slab(zoom)
			case "watch": watch(zoom)
			case "vision": vision(zoom)
			case "airpods":
				if device.line == "max" { headphones(zoom) } else { earbuds(zoom) }
			case "homeview": homeView(zoom)
			case "appletv": boxFaces(zoom)
			case "mac":
				if device.line.hasPrefix("macbook") {
					macBook(zoom)
				} else if device.line == "imac" {
					iMac(zoom)
				} else {
					boxFaces(zoom)
				}
			default: EmptyView()
		}
	}

	private var controls: [String] {
		(device.specs["buttons"]?.value.strings ?? []) + (device.specs["controls"]?.value.strings ?? [])
	}

	private func button(_ name: String, detail: String? = nil, points: [CGPoint], side: DiagramCallout.Side, exit: DiagramCallout.Exit = .sideways, hasDot: Bool = false) -> DiagramCallout? {
		guard controls.contains(name) else { return nil }
		return DiagramCallout(id: name, title: name, detail: detail, symbols: [Device.buttonSymbol(for: name, category: device.category)], points: points, side: side, exit: exit, hasDot: hasDot)
	}

	// MARK: iPhone and iPad

	@ViewBuilder private func slab(_ zoom: CGFloat) -> some View {
		let isDuo = device.line == "duo"
		let width = isDuo ? DeviceDrawing.duoClosedSize.width : device.number("width") ?? 70
		let height = isDuo ? DeviceDrawing.duoClosedSize.height : device.number("height") ?? 150
		let scale = min(178 / height, 116 / width) * zoom
		if var art = DeviceDrawing.front(of: device, scale: scale, fold: .closed) {
			let _ = drawPort(on: &art, width: width, height: height)
			CalloutDiagram(art: art, callouts: slabCallouts(art, width: width, height: height))
		}
	}

	private func drawPort(on art: inout DiagramArt, width: Double, height: Double) {
		guard let port = device.specs["port"]?.value.string else { return }
		let length = port.contains("30-pin") ? 21.0 : port.contains("Lightning") ? 7.6 : 9
		let thickness = 2.2 / art.scale
		art.dark(art.rounded(width / 2 - length / 2, height - thickness / 2, length, thickness, radius: thickness / 2), fill: 0.5)
	}

	private func slabCallouts(_ art: DiagramArt, width: Double, height: Double) -> [DiagramCallout] {
		let clearance: CGFloat = 4.5
		var result: [DiagramCallout] = []
		let placed = DeviceControl.all(for: device, width: width, height: height)
		var seen = Set<DeviceControl.Kind>()
		for control in placed where seen.insert(control.kind).inserted {
			guard let name = controls.first(where: { control.kind.names.contains($0) }) else { continue }
			let parts = placed.filter { $0.kind == control.kind }
			let points = parts.map { part in
				switch part.edge {
					case .leading: CGPoint(x: -clearance, y: part.centre * art.scale)
					case .trailing: CGPoint(x: art.size.width + clearance - (part.isFlush ? 2 : 0), y: part.centre * art.scale)
					case .top: CGPoint(x: part.centre * art.scale, y: -clearance)
					case .bottom: CGPoint(x: part.centre * art.scale, y: art.size.height + clearance)
				}
			}
			let side: DiagramCallout.Side = switch control.edge {
				case .leading: .left
				case .trailing: .right
				default: control.centre < width / 2 ? .left : .right
			}
			if let callout = button(name, points: points, side: side, exit: control.edge == .top ? .up : .sideways) { result.append(callout) }
		}
		// The Home button and port are in the middle, so each takes the side with more room.
		let isLeftBusier = result.count { $0.side == .left } > result.count { $0.side == .right }
		if let screen = DeviceOutline(device)?.screen {
			let below = height - screen.y - screen.height
			let radius = DeviceDrawing.homeDiameter(of: device) / 2
			let side: DiagramCallout.Side = isLeftBusier ? .left : .right
			let edge = CGPoint(x: (width / 2 + (side == .left ? -radius : radius)) * art.scale, y: (height - below / 2) * art.scale)
			if let home = button("Home Button", points: [edge], side: side) { result.append(home) }
		}
		if let port = device.specs["port"]?.value.string, !port.isEmpty {
			let side: DiagramCallout.Side = controls.contains("Home Button") ? (isLeftBusier ? .right : .left) : (isLeftBusier ? .right : .left)
			result.append(DiagramCallout(id: "port", title: port, symbols: [Device.portSymbol(for: port)], points: [CGPoint(x: art.size.width / 2, y: art.size.height + 3)], side: side, exit: .down))
		}
		return result
	}

	// MARK: Apple Watch and Vision Pro

	@ViewBuilder private func watch(_ zoom: CGFloat) -> some View {
		let height = device.number("height") ?? 45, width = device.number("width") ?? 38
		if let art = DeviceDrawing.watchFront(device, scale: min(136 / height, 112 / width) * zoom) {
			let places = DeviceDrawing.WatchControls(device, height: height)
			let centre = height / 2
			let buttonMiddle = (places.button.lowerBound + places.button.upperBound) / 2
			let isUltra = device.line == "ultra"
			let crownEdge = isUltra ? art.size.width + 3 : art.size.width + max(2.27 * art.scale, 3) + 3
			CalloutDiagram(art: art, callouts: [
				button("Digital Crown", points: [CGPoint(x: crownEdge, y: (centre + places.crown) * art.scale)], side: .right),
				button("Side Button", points: [CGPoint(x: isUltra ? (width - 2.2) * art.scale + 4 : art.size.width + 4.5, y: (centre + buttonMiddle) * art.scale)], side: .right),
				button("Action Button", points: [CGPoint(x: -4.5, y: (centre + 4.2) * art.scale)], side: .left),
			].compactMap(\.self))
		}
	}

	private func vision(_ zoom: CGFloat) -> some View {
		let width = device.number("width") ?? 159, height = device.number("height") ?? 89
		let art = DeviceDrawing.visionFront(width: width, height: height, scale: 128 / width * zoom)
		let crown = DeviceDrawing.visionControls.crown, top = DeviceDrawing.visionControls.button
		return CalloutDiagram(art: art, callouts: [
			button("Digital Crown", points: [CGPoint(x: crown.x * art.size.width - 7 * zoom, y: crown.y * art.size.height - 5)], side: .left),
			button("Top Button", points: [CGPoint(x: top.x * art.size.width + 8 * zoom, y: top.y * art.size.height - 5)], side: .right),
		].compactMap(\.self), gap: 18)
	}

	// MARK: AirPods

	private func headphones(_ zoom: CGFloat) -> some View {
		let height = device.number("height") ?? 187.3, depth = device.number("depth") ?? 83.4
		var art = DeviceDrawing.airPodsMaxSide(width: depth, height: height, scale: 178 / height * zoom)
		let port = device.specs["chargingPort"]?.value.string
		let thickness = 2.2 / art.scale
		art.dark(art.rounded(depth / 2 - 4.5, height - thickness / 2, 9, thickness, radius: thickness / 2), fill: 0.5)
		var callouts = [
			button("Digital Crown", points: [CGPoint(x: 0.205 * art.size.width - 2, y: 0.515 * art.size.height)], side: .left),
			button("Listening Mode Button", points: [CGPoint(x: 0.81 * art.size.width + 2, y: 0.515 * art.size.height)], side: .right),
		].compactMap(\.self)
		if let port, !port.isEmpty {
			callouts.append(DiagramCallout(id: "port", title: port, detail: "Charging Port", symbols: [Device.portSymbol(for: port)], points: [CGPoint(x: art.size.width / 2, y: art.size.height + 3)], side: .right, exit: .down))
		}
		return CalloutDiagram(art: art, callouts: callouts)
	}

	private func earbuds(_ zoom: CGFloat) -> some View {
		let height = device.number("height") ?? 30.9, width = device.number("width") ?? 20
		let art = DeviceDrawing.airPodFront(device, width: width, height: height, scale: 134 / height * zoom)
		let isPro = device.line == "pro"
		let stem = isPro ? (0.103, 0.415) : (0.094, 0.457)
		// Both are in the stem, so say what each one is for.
		let hasBoth = controls.contains("Force Sensor") && controls.contains("Touch Control")
		return CalloutDiagram(art: art, callouts: [
			button("Force Sensor", detail: hasBoth ? "Press the stem" : nil, points: [CGPoint(x: stem.0 * art.size.width - 2, y: (isPro ? 0.72 : 0.76) * art.size.height)], side: .left),
			button("Touch Control", detail: hasBoth ? "Swipe for volume" : nil, points: [CGPoint(x: stem.1 * art.size.width + 2, y: 0.72 * art.size.height)], side: .right),
			button("Double-Tap", points: [CGPoint(x: -2, y: 0.185 * art.size.height)], side: .left),
		].compactMap(\.self))
	}

	// MARK: HomeView

	@ViewBuilder private func homeView(_ zoom: CGFloat) -> some View {
		if let port = device.specs["port"]?.value.string {
			let symbol = Device.portSymbol(for: port)
			if device.line == "wall-mount" {
				let size = device.number("width") ?? 145.5
				let art = DeviceDrawing.homeViewBack(device, scale: 138 / size * zoom)
				CalloutDiagram(art: art, callouts: [
					DiagramCallout(id: "port", title: port, symbols: [symbol], points: [CGPoint(x: art.size.width / 2 + 5 * art.scale, y: DeviceDrawing.homeViewBackPort * art.size.height)], side: .right),
				])
			} else {
				let art = DeviceDrawing.homeViewStandSide(scale: 170 / DeviceDrawing.homeViewStand.height * zoom)
				CalloutDiagram(art: art, callouts: [
					DiagramCallout(id: "port", title: port, symbols: [symbol], points: [CGPoint(x: art.size.width + 3, y: art.size.height - 7 * art.scale)], side: .right),
				])
			}
		}
	}

	// MARK: Macs and Apple TV

	private var thunderboltName: String {
		guard let version = device.specs["thunderboltVersion"]?.value.string, version != "None" else { return "Thunderbolt" }
		return version
	}

	private func label(for kind: DeviceDrawing.Port.Kind) -> (title: String, detail: String?, symbol: HardwareSymbol)? {
		switch kind {
			case .thunderbolt: (thunderboltName, nil, .custom("thunderbolt"))
			case .usbC: ("USB-C", nil, .custom("port.usb.c"))
			case .usbA: ("USB-A", nil, .custom("port.usb.a"))
			case .hdmi: (device.specs["hdmiVersion"]?.value.string ?? "HDMI", device.specs["hdmiMax"]?.value.string, .custom("port.hdmi"))
			case .headphone: ("3.5mm Headphone Jack", nil, .system("audio.jack.stereo"))
			case .sdCard: ("SDXC Card Slot", nil, .system("sdcard"))
			case .magSafe: ("MagSafe", nil, .custom("magsafe.cable.connector"))
			case .ethernet: ethernetName.map { ($0, nil, .custom("port.ethernet")) }
			case .power: nil
		}
	}

	/// Some Macs offer faster Ethernet as an option. It's still one port.
	private var ethernetName: String? {
		guard let speeds = device.specs["ethernet"]?.value.strings, let first = speeds.first else { return nil }
		guard speeds.count > 1 else { return first }
		return speeds.dropLast().map { $0.replacing(" Ethernet", with: "") }.joined(separator: ", ") + " or " + (speeds.last ?? "")
	}

	private func macBook(_ zoom: CGFloat) -> some View {
		let width = device.number("width") ?? 304, depth = device.number("depth") ?? 215
		var art = DeviceDrawing.macBookOpen(device, width: width, depth: depth, scale: 116 / width * zoom)
		let ports = DeviceDrawing.macBookPorts(device)
		let hinge = depth
		let thickness = 2.4 / art.scale
		var callouts: [DiagramCallout] = []
		for (index, port) in (ports.left + ports.right).enumerated() {
			let y = hinge + port.y * depth, length = DeviceDrawing.edgeLength(of: port.kind)
			art.dark(art.rounded(port.x * width - thickness / 2, y - length / 2, thickness, length, radius: thickness / 2), fill: 0.5)
			guard let label = label(for: port.kind) else { continue }
			let isLeft = port.x < 0.5
			let edge: CGFloat = isLeft ? -3.5 : art.size.width + 3.5
			callouts.append(DiagramCallout(
				id: "\(index)", title: label.title, detail: label.detail, symbols: [label.symbol],
				points: [CGPoint(x: edge, y: y * art.scale)], side: isLeft ? .left : .right
			))
		}
		return CalloutDiagram(art: art, callouts: callouts, gap: 21)
	}

	private func iMac(_ zoom: CGFloat) -> some View {
		let width = device.number("width") ?? 547, height = device.number("height") ?? 461
		let art = DeviceDrawing.iMacBack(width: width, height: height, scale: 142 / width * zoom)
		var ports = DeviceDrawing.iMacPorts.enumerated().compactMap { index, port -> PortFaceDiagram.Port? in
			guard let label = label(for: port.kind) else { return nil }
			let isJack = port.kind == .headphone
			return PortFaceDiagram.Port(
				id: "\(index)", title: label.title, symbol: label.symbol,
				point: CGPoint(x: port.x * art.size.width + (isJack ? 3 : 0), y: port.y * art.size.height + (isJack ? 0 : 5)),
				side: isJack ? .right : .left, isBeside: isJack
			)
		}
		if let ethernetName {
			let spot = DeviceDrawing.iMacAdapterPort
			ports.append(PortFaceDiagram.Port(id: "ethernet", title: ethernetName, detail: "On the power adapter", symbol: .custom("port.ethernet"), point: CGPoint(x: spot.x * art.scale, y: spot.y * art.scale + 4), side: .right))
		}
		return PortFaceDiagram(art: art, ports: ports)
	}

	/// The front and back of a box, for the faces that have ports.
	private func boxFaces(_ zoom: CGFloat) -> some View {
		let width = device.number("width") ?? 127, height = device.number("height") ?? 50
		let ports = DeviceDrawing.boxPorts(device)
		let scale = (device.line == "mac-studio" ? 160 : 190) / width * (zoom > 1 ? 1.3 : 1)
		return VStack(spacing: 20) {
			if !ports.front.isEmpty {
				face("Front", ports: ports.front, isBack: false, width: width, height: height, scale: scale)
			}
			face("Back", ports: ports.back, isBack: true, width: width, height: height, scale: scale)
		}
	}

	private func face(_ title: LocalizedStringKey, ports: [DeviceDrawing.Port], isBack: Bool, width: Double, height: Double, scale: CGFloat) -> some View {
		let art = DeviceDrawing.boxWithPorts(device, width: width, height: height, isBack: isBack, scale: scale)
		let labelled = ports.enumerated().compactMap { index, port -> PortFaceDiagram.Port? in
			guard let label = label(for: port.kind) else { return nil }
			let reach = switch port.kind {
				case .usbA: 7.6
				case .ethernet: 6.4
				case .thunderbolt, .usbC: 5.4
				default: 3.4
			}
			// These have another port right below HDMI, so its line leaves from one side.
			let isCrowded = port.kind == .hdmi && ["apple-tv-hd-4th-generation", "apple-tv-2nd-generation", "apple-tv-3rd-generation"].contains(device.id)
			return PortFaceDiagram.Port(
				id: "\(index)", title: label.title, detail: label.detail, symbol: label.symbol,
				point: CGPoint(x: (port.x * width - (isCrowded ? 6 : 0)) * scale, y: (port.y * height + reach) * scale + 1),
				side: port.x < 0.52 ? .left : .right
			)
		}
		return VStack(spacing: 9) {
			Text(title)
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
			PortFaceDiagram(art: art, ports: labelled)
		}
	}
}
