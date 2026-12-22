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
		let width = device.number("widthClosed") ?? device.number("width") ?? 70
		let height = device.number("heightClosed") ?? device.number("height") ?? 150
		let scale = min(178 / height, 102 / width) * zoom
		if var art = DeviceDrawing.front(of: device, scale: scale, state: .closed) {
			let _ = drawPort(on: &art, height: height)
			CalloutDiagram(art: art, callouts: slabCallouts(art, width: width), showsDiagonal: false)
		}
	}

	private func drawPort(on art: inout DiagramArt, height: Double) {
		guard let port = device.part(.port, on: .bottom, state: .closed), let x = port.x, let length = port.width else { return }
		let thickness = 2.2 / art.scale
		art.dark(art.rounded(x - length / 2, height - thickness / 2, length, thickness, radius: thickness / 2), fill: 0.5)
	}

	private func slabCallouts(_ art: DiagramArt, width: Double) -> [DiagramCallout] {
		let clearance: CGFloat = 4.5
		var result: [DiagramCallout] = []
		let placed = DeviceControl.all(for: device, state: .closed)
		var seen = Set<LayoutPart.Kind>()
		for control in placed where seen.insert(control.kind).inserted {
			guard let name = control.name else { continue }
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
		if let home = device.part(.home, on: .front), let centre = home.centre, let size = home.width {
			let side: DiagramCallout.Side = isLeftBusier ? .left : .right
			let edge = CGPoint(x: (centre.x + (side == .left ? -size : size) / 2) * art.scale, y: centre.y * art.scale)
			if let callout = button("Home Button", points: [edge], side: side) { result.append(callout) }
		}
		if let port = device.specs["port"]?.value.string, !port.isEmpty, let x = device.part(.port, on: .bottom, state: .closed)?.x {
			let side: DiagramCallout.Side = controls.contains("Home Button") ? (isLeftBusier ? .right : .left) : (isLeftBusier ? .right : .left)
			result.append(DiagramCallout(id: "port", title: port, symbols: [Device.portSymbol(for: port)], points: [CGPoint(x: x * art.scale, y: art.size.height + 3)], side: side, exit: .down))
		}
		return result
	}

	// MARK: Apple Watch and Vision Pro

	@ViewBuilder private func watch(_ zoom: CGFloat) -> some View {
		let height = device.number("height") ?? 45, width = device.number("width") ?? 38
		if let art = DeviceDrawing.watchFront(device, scale: min(136 / height, 112 / width) * zoom) {
			let hasGuard = device.part(.crownGuard, on: .right) != nil
			let crownEdge = art.size.width + (hasGuard ? 3 : max(2.27 * art.scale, 3) + 3)
			CalloutDiagram(art: art, callouts: [
				device.part(.crown, on: .right)?.y.flatMap { button("Digital Crown", points: [CGPoint(x: crownEdge, y: $0 * art.scale)], side: .right) },
				device.part(.side, on: .right)?.y.flatMap { button("Side Button", points: [CGPoint(x: art.size.width + (hasGuard ? 3 : 4.5), y: $0 * art.scale)], side: .right) },
				device.part(.action, on: .left)?.y.flatMap { button("Action Button", points: [CGPoint(x: -4.5, y: $0 * art.scale)], side: .left) },
			].compactMap(\.self), showsDiagonal: false)
		}
	}

	private func vision(_ zoom: CGFloat) -> some View {
		let width = device.number("width") ?? 159, height = device.number("height") ?? 89
		let art = DeviceDrawing.visionFront(device, width: width, height: height, scale: 128 / width * zoom)
		return CalloutDiagram(art: art, callouts: [
			beside(.crown, named: "Digital Crown", on: .front, in: art, raised: 5), beside(.top, named: "Top Button", on: .front, in: art, raised: 5),
		].compactMap(\.self), showsDiagonal: false, gap: 18)
	}

	/// A label for a control on the drawing itself, on whichever side it's nearer unless one is given.
	private func beside(
		_ kind: LayoutPart.Kind, named name: String, on face: LayoutPart.Face, in art: DiagramArt, side: DiagramCallout.Side? = nil, detail: String? = nil, raised: CGFloat = 0
	) -> DiagramCallout? {
		guard let part = device.part(kind, on: face), let centre = part.centre, let width = part.width else { return nil }
		let side = side ?? (centre.x * art.scale < art.size.width / 2 ? .left : .right)
		let x = centre.x * art.scale + (width / 2 * art.scale + 2) * (side == .left ? -1 : 1)
		return button(name, detail: detail, points: [CGPoint(x: x, y: centre.y * art.scale - raised)], side: side)
	}

	// MARK: AirPods

	private func headphones(_ zoom: CGFloat) -> some View {
		let height = device.number("height") ?? 187.3, depth = device.number("depth") ?? 83.4
		var art = DeviceDrawing.airPodsMaxSide(device, width: depth, height: height, scale: 178 / height * zoom)
		let port = device.specs["chargingPort"]?.value.string
		let place = device.part(.port, on: .right)
		if let centre = place?.centre, let length = place?.width {
			let thickness = 2.2 / art.scale
			art.dark(art.rounded(centre.x - length / 2, centre.y - thickness / 2, length, thickness, radius: thickness / 2), fill: 0.5)
		}
		var callouts = [
			beside(.crown, named: "Digital Crown", on: .right, in: art), beside(.listeningMode, named: "Listening Mode Button", on: .right, in: art),
		].compactMap(\.self)
		if let port, !port.isEmpty, let x = place?.x {
			callouts.append(DiagramCallout(id: "port", title: port, detail: "Charging Port", symbols: [Device.portSymbol(for: port)], points: [CGPoint(x: x * art.scale, y: art.size.height + 3)], side: .right, exit: .down))
		}
		return CalloutDiagram(art: art, callouts: callouts, showsDiagonal: false)
	}

	private func earbuds(_ zoom: CGFloat) -> some View {
		let height = device.number("height") ?? 30.9, width = device.number("width") ?? 20
		let art = DeviceDrawing.airPodFront(device, width: width, height: height, scale: 134 / height * zoom)
		// Both are in the stem, so say what each one is for.
		let hasBoth = controls.contains("Force Sensor") && controls.contains("Touch Control")
		return CalloutDiagram(art: art, callouts: [
			beside(.forceSensor, named: "Force Sensor", on: .front, in: art, side: .left, detail: hasBoth ? "Press the stem" : nil),
			beside(.touchControl, named: "Touch Control", on: .front, in: art, side: .right, detail: hasBoth ? "Swipe for volume" : nil),
			beside(.doubleTap, named: "Double-Tap", on: .front, in: art, side: .left),
		].compactMap(\.self), showsDiagonal: false)
	}

	// MARK: HomeView

	@ViewBuilder private func homeView(_ zoom: CGFloat) -> some View {
		if let port = device.specs["port"]?.value.string, let place = device.part(.port, on: .back), let centre = place.centre {
			let symbol = Device.portSymbol(for: port)
			if device.line == "wall-mount" {
				let size = device.number("width") ?? 145.5
				let art = DeviceDrawing.homeViewBack(device, scale: 138 / size * zoom)
				CalloutDiagram(art: art, callouts: [
					DiagramCallout(id: "port", title: port, symbols: [symbol], points: [CGPoint(x: (centre.x + (place.width ?? 0) / 2 + 0.5) * art.scale, y: centre.y * art.scale)], side: .right),
				], showsDiagonal: false)
			} else {
				let art = DeviceDrawing.homeViewStandSide(scale: 170 / DeviceDrawing.homeViewStand.height * zoom)
				CalloutDiagram(art: art, callouts: [
					DiagramCallout(id: "port", title: port, symbols: [symbol], points: [CGPoint(x: art.size.width + 3, y: centre.y * art.scale)], side: .right),
				], showsDiagonal: false)
			}
		}
	}

	// MARK: Macs and Apple TV

	private var thunderboltName: String {
		guard let version = device.specs["thunderboltVersion"]?.value.string, version != "None" else { return "Thunderbolt" }
		return version
	}

	private func label(for kind: LayoutPart.Kind?) -> (title: String, detail: String?, symbol: HardwareSymbol)? {
		switch kind {
			case .thunderbolt: (thunderboltName, nil, .custom("thunderbolt"))
			case .usbC: ("USB-C", nil, .custom("port.usb.c"))
			case .usbA: ("USB-A", nil, .custom("port.usb.a"))
			case .hdmi: (device.specs["hdmiVersion"]?.value.string ?? "HDMI", device.specs["hdmiMax"]?.value.string, .custom("port.hdmi"))
			case .headphone: ("3.5mm Headphone Jack", nil, .system("audio.jack.stereo"))
			case .sdCard: ("SDXC Card Slot", nil, .system("sdcard"))
			case .magSafe: ("MagSafe", nil, .custom("magsafe.cable.connector"))
			case .ethernet: ethernetName.map { ($0, nil, .custom("port.ethernet")) }
			default: nil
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
		let hinge = DeviceDrawing.macBookLidThickness(scale: art.scale)
		let thickness = 2.4 / art.scale
		var callouts: [DiagramCallout] = []
		for face in [LayoutPart.Face.left, .right] {
			let isLeft = face == .left
			for (index, port) in device.parts(on: face).enumerated() {
				guard let along = port.y, let length = port.height else { continue }
				let y = hinge + along
				art.dark(art.rounded((isLeft ? 0 : width) - thickness / 2, y - length / 2, thickness, length, radius: thickness / 2), fill: 0.5)
				guard let label = label(for: port.kind) else { continue }
				callouts.append(DiagramCallout(
					id: "\(face)\(index)", title: label.title, detail: label.detail, symbols: [label.symbol],
					points: [CGPoint(x: isLeft ? -3.5 : art.size.width + 3.5, y: y * art.scale)], side: isLeft ? .left : .right
				))
			}
		}
		return CalloutDiagram(art: art, callouts: callouts, showsDiagonal: false, gap: 21)
	}

	private func iMac(_ zoom: CGFloat) -> some View {
		let width = device.number("width") ?? 547, height = device.number("height") ?? 461
		let art = DeviceDrawing.iMacBack(device, width: width, height: height, scale: 142 / width * zoom)
		var ports = device.parts(on: .back).enumerated().compactMap { index, port -> PortFaceDiagram.Port? in
			guard let label = label(for: port.kind), let centre = port.centre else { return nil }
			return PortFaceDiagram.Port(
				id: "\(index)", title: label.title, symbol: label.symbol,
				point: CGPoint(x: centre.x * art.scale, y: centre.y * art.scale + 5), side: centre.x < width / 2 ? .left : .right
			)
		}
		// From behind, the left edge is on the right.
		if let label = label(for: .headphone), let y = device.part(.headphone, on: .left)?.y {
			ports.append(PortFaceDiagram.Port(id: "headphone", title: label.title, symbol: label.symbol, point: CGPoint(x: art.size.width + 3, y: y * art.scale), side: .right, isBeside: true))
		}
		if let ethernetName, device.part(.ethernet, on: .powerAdapter) != nil {
			let spot = DeviceDrawing.iMacAdapterPort
			ports.append(PortFaceDiagram.Port(id: "ethernet", title: ethernetName, detail: "On the power adapter", symbol: .custom("port.ethernet"), point: CGPoint(x: spot.x * art.scale, y: spot.y * art.scale + 4), side: .right))
		}
		return PortFaceDiagram(art: art, ports: ports)
	}

	/// The front and back of a box, for the faces that have ports.
	private func boxFaces(_ zoom: CGFloat) -> some View {
		let width = device.number("width") ?? 127, height = device.number("height") ?? 50
		let scale = (device.line == "mac-studio" ? 160 : 190) / width * (zoom > 1 ? 1.3 : 1)
		return VStack(spacing: 20) {
			ForEach([LayoutPart.Face.front, .back], id: \.self) { side in
				let ports = device.parts(on: side).filter { label(for: $0.kind) != nil }
				if !ports.isEmpty {
					face(side == .front ? "Front" : "Back", ports: ports, isBack: side == .back, width: width, height: height, scale: scale)
				}
			}
		}
	}

	private func face(_ title: LocalizedStringKey, ports: [LayoutPart], isBack: Bool, width: Double, height: Double, scale: CGFloat) -> some View {
		let art = DeviceDrawing.boxWithPorts(device, width: width, height: height, isBack: isBack, scale: scale)
		let labelled = ports.enumerated().compactMap { index, port -> PortFaceDiagram.Port? in
			guard let label = label(for: port.kind), let centre = port.centre, let tall = port.height else { return nil }
			// Where another port is right below, the line leaves from one side.
			let isCrowded = device.parts(on: isBack ? .back : .front).contains { other in
				guard let below = other.centre, let across = port.width else { return false }
				return below.y > centre.y + 1 && abs(below.x - centre.x) < across / 3
			}
			return PortFaceDiagram.Port(
				id: "\(index)", title: label.title, detail: label.detail, symbol: label.symbol,
				point: CGPoint(x: (centre.x - (isCrowded ? (port.width ?? 0) * 0.4 : 0)) * scale, y: (centre.y + tall / 2 + 0.7) * scale + 1),
				side: centre.x < width * 0.52 ? .left : .right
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
