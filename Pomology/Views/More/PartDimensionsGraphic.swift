import Defaults
import SwiftUI

/// An accessory's size on drawings to scale, like a device's.
struct PartDimensionsGraphic: View {
	@Default(.units) private var units
	let part: Part

	private struct Sizes {
		let shape: AccessoryShape
		let width: Double
		/// `nil` only for the first Magic Trackpad, which has no height and is drawn from above alone.
		let height: Double?
		let depth: Double
	}

	/// Only what has a drawing of its own and every size it needs.
	private var sizes: Sizes? {
		func number(_ key: String) -> Double? { part.specs[key]?.value.number }
		guard part.type != .legacy, let shape = AccessoryShape(id: part.id), let width = number("productWidth"), let depth = number("productDepth") else { return nil }
		let height = number("productHeight")
		if case .firstTrackpad = shape { return Sizes(shape: shape, width: width, height: nil, depth: depth) }
		guard let height else { return nil }
		return Sizes(shape: shape, width: width, height: height, depth: depth)
	}

	var hasItems: Bool { sizes != nil }

	/// The specs this shows, so the rows below don't repeat them.
	var shownKeys: Set<String> {
		guard let sizes else { return [] }
		var keys: Set = ["productWidth", "productDepth", "productWeight"]
		if sizes.height != nil { keys.insert("productHeight") }
		// The display's drawing is marked with its diagonal.
		if part.type == .display { keys.insert("displaySize") }
		return keys
	}

	var body: some View {
		if let sizes {
			DiagramPanel { zoom in
				VStack(spacing: 16) {
					diagram(sizes, zoom: zoom)
					if let weight = part.specs["productWeight"]?.value.number {
						DimensionWeightBadge(weight: weight, units: units)
					}
				}
			}
		}
	}

	@ViewBuilder private func diagram(_ sizes: Sizes, zoom: CGFloat) -> some View {
		let shape = sizes.shape, width = sizes.width, depth = sizes.depth
		if shape.liesFlat {
			let scale = flatScale(shape, width: width, depth: depth) * zoom
			DimensionedViews(
				front: DeviceDrawing.accessoryTop(shape, width: width, depth: depth, scale: scale),
				side: sizes.height.map { DeviceDrawing.accessoryEdge(shape, height: $0, depth: depth, scale: scale) },
				// Seen from above, what's down the page is the depth and the edge shows the height.
				width: formatted(width), height: formatted(depth), depth: sizes.height.map(formatted) ?? ""
			)
		} else if let height = sizes.height {
			if part.type == .remote {
				// One scale for every remote, so their sizes can be compared.
				let scale = 1.6 * zoom
				DimensionedViews(
					front: DeviceDrawing.remoteFront(shape, width: width, length: height, scale: scale),
					side: DeviceDrawing.remoteSide(shape, depth: depth, length: height, scale: scale),
					width: formatted(width), height: formatted(height), depth: formatted(depth)
				)
			} else {
				let scale = 230 / (width + depth) * zoom
				DimensionedViews(
					front: DeviceDrawing.displayFront(shape, width: width, height: height, inches: part.specs["displaySize"]?.value.number, scale: scale),
					side: DeviceDrawing.displaySide(shape, depth: depth, height: height, width: width, scale: scale),
					width: formatted(width), height: formatted(height), depth: formatted(depth),
					note: note(for: shape)
				)
			}
		}
	}

	/// Points for each millimetre, chosen so both views fit a phone.
	private func flatScale(_ shape: AccessoryShape, width: Double, depth: Double) -> CGFloat {
		switch shape {
			case .keyboard: 200 / width
			case .mouse: 170 / depth
			case .chargingDock: 1.5
			default: 1.15
		}
	}

	private func note(for shape: AccessoryShape) -> String? {
		switch shape {
			case .proDisplay: String(localized: "Without a stand")
			case .studioDisplay(isXDR: true): String(localized: "With the stand at its lowest")
			default: nil
		}
	}

	private func formatted(_ value: Double) -> String {
		units.text(value, unit: "mm")
	}
}

private struct PartDimensionsPreview: View {
	@Environment(\.catalogue) private var catalogue
	let ids: [String]

	var body: some View {
		ScrollView {
			VStack(spacing: 14) {
				ForEach(ids, id: \.self) { id in
					if let part = catalogue.parts[id] { PartDimensionsGraphic(part: part) }
				}
			}
			.padding()
		}
	}
}

#Preview("Keyboards") {
	PartDimensionsPreview(ids: ["magic-keyboard-usb-c", "magic-keyboard-with-touch-id-usb-c", "magic-keyboard-with-touch-id-and-numeric-keypad-usb-c"])
}

#Preview("Mouse, trackpads and dock") {
	PartDimensionsPreview(ids: ["magic-mouse-usb-c", "magic-trackpad-usb-c", "magic-trackpad", "apple-watch-magnetic-charging-dock"])
}

#Preview("Remotes") {
	PartDimensionsPreview(ids: ["apple-remote-white", "apple-remote-aluminium", "siri-remote-1st-generation", "siri-remote-4th-generation"])
}

#Preview("Displays") {
	PartDimensionsPreview(ids: ["cinema-hd-display-23-inch", "led-cinema-display-27-inch", "studio-display", "studio-display-xdr", "pro-display-xdr"])
}
