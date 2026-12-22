import Foundation

/// Reading where a device's parts are from the catalogue. A part whose position isn't known isn't listed, so it isn't drawn.
extension LayoutPart {
	enum Kind: String {
		case ringSwitch = "ring-switch", sideSwitch = "side-switch", action = "action-button", volume = "volume-button"
		case side = "side-button", top = "top-button", cameraControl = "camera-control", home = "home-button"
		case crown = "digital-crown", crownGuard = "crown-guard", listeningMode = "listening-mode-button", power = "power-button"
		case forceSensor = "force-sensor", touchControl = "touch-control", doubleTap = "double-tap-sensor"
		case display, notch, dynamicIsland = "dynamic-island", frontCamera = "front-camera", earpiece
		case mainCamera = "main-camera", ultraWideCamera = "ultra-wide-camera", telephotoCamera = "telephoto-camera"
		case plateau = "camera-plateau", flash, microphone, lidar = "lidar-scanner", ambientLight = "ambient-light-sensor"
		case sensorDome = "sensor-dome", watchCase = "case", statusLight = "status-light"
		case port, thunderbolt = "thunderbolt-port", usbC = "usb-c-port", usbA = "usb-a-port", hdmi = "hdmi-port", ethernet = "ethernet-port"
		case headphone = "headphone-jack", sdCard = "sd-card-slot", magSafe = "magsafe-port", powerPort = "power-port"
		case componentVideo = "component-video-port", audio = "audio-port", opticalAudio = "optical-audio-port", service = "service-port"

		var isLens: Bool { self == .mainCamera || self == .ultraWideCamera || self == .telephotoCamera }
	}

	enum Face: String {
		case front, back, left, right, top, bottom
		/// The iMac's power adapter, which has its Ethernet port.
		case powerAdapter = "power-adapter"
	}

	enum State: String {
		case open, closed
		/// The charging case, for AirPods.
		case chargingCase = "case"
	}

	var kind: Kind? { Kind(rawValue: part) }

	/// Its middle, for a part placed both ways.
	var centre: (x: Double, y: Double)? {
		guard let x, let y else { return nil }
		return (x, y)
	}
}

extension Device {
	/// The parts on one face, in the catalogue's order. The ones that are the same however the device is folded are always included.
	func parts(on face: LayoutPart.Face, state: LayoutPart.State? = nil) -> [LayoutPart] {
		(layout ?? []).filter { $0.face == face.rawValue && ($0.state == nil || $0.state == state?.rawValue) }
	}

	func parts(_ kind: LayoutPart.Kind, on face: LayoutPart.Face, state: LayoutPart.State? = nil) -> [LayoutPart] {
		parts(on: face, state: state).filter { $0.kind == kind }
	}

	func part(_ kind: LayoutPart.Kind, on face: LayoutPart.Face, state: LayoutPart.State? = nil) -> LayoutPart? {
		parts(kind, on: face, state: state).first
	}
}

/// A button on a device's edge, seen from the front.
struct DeviceControl {
	let kind: LayoutPart.Kind
	let edge: DiagramArt.Edge
	/// From the top for a side edge, or from the left for the top edge.
	let centre: Double
	let half: Double
	/// Camera Control sits level with the edge rather than standing out.
	var isFlush: Bool { kind == .cameraControl }

	/// The button's name in the catalogue.
	var name: String? {
		switch kind {
			case .ringSwitch: "Ring/Silent Switch"
			case .sideSwitch: "Side Switch"
			case .action: "Action Button"
			case .volume: "Volume Buttons"
			case .side: "Side Button"
			case .top: "Top Button"
			case .cameraControl: "Camera Control"
			default: nil
		}
	}

	static func all(for device: Device, state: LayoutPart.State? = nil) -> [DeviceControl] {
		let edges: [(LayoutPart.Face, DiagramArt.Edge)] = [(.left, .leading), (.right, .trailing), (.top, .top)]
		return edges.flatMap { face, edge in
			device.parts(on: face, state: state).compactMap { part in
				guard let kind = part.kind, let centre = edge == .top ? part.x : part.y, let length = edge == .top ? part.width : part.height else { return nil }
				let control = DeviceControl(kind: kind, edge: edge, centre: centre, half: length / 2)
				return control.name == nil ? nil : control
			}
		}
	}
}
