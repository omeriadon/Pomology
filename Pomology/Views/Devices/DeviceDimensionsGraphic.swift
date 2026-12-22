import Defaults
import SwiftUI

/// A device's size, on drawings to scale. Views of the same device always share one scale, so they can be compared.
struct DeviceDimensionsGraphic: View {
	@Default(.units) private var units
	let device: Device

	var body: some View {
		if let height = device.number("height"), let width = device.number("width") {
			DiagramPanel { zoom in
				VStack(spacing: 16) {
					diagram(width: width, height: height, depth: device.number("depth"), zoom: zoom)
					if let weight = device.number("weight") {
						weightBadge(weight, caseWeight: chargingCase?.weight)
					}
				}
			}
		}
	}

	@ViewBuilder private func diagram(width: Double, height: Double, depth: Double?, zoom: CGFloat) -> some View {
		if let depth {
			switch device.category {
				case "iphone" where device.number("heightClosed") != nil:
					folding(width: width, height: height, depth: depth, zoom: zoom)
				case "iphone", "ipad":
					slab(width: width, height: height, depth: depth, zoom: zoom)
				case "watch":
					let scale = min(116 / height, 170 / (width + depth)) * zoom
					if let front = DeviceDrawing.watchFront(device, scale: scale) {
						pair(front, DeviceDrawing.watchSide(device, height: height, depth: depth, scale: scale), width: width, height: height, depth: depth)
					}
				case "airpods":
					airPods(width: width, height: height, depth: depth, zoom: zoom)
				case "homepod":
					let scale = 122 / height * zoom
					pair(DeviceDrawing.homePod(device, width: width, height: height, scale: scale), nil, width: width, height: height, depth: depth)
				case "homeview":
					homeView(width: width, height: height, depth: depth, zoom: zoom)
				case "vision":
					let scale = 230 / (width + depth) * zoom
					pair(
						DeviceDrawing.visionFront(device, width: width, height: height, scale: scale), DeviceDrawing.visionSide(width: depth, height: height, scale: scale),
						width: width, height: height, depth: depth
					)
				case "appletv":
					box(width: width, height: height, depth: depth, zoom: zoom)
				case "ipod":
					let scale = min(168 / height, 150 / (width + depth), 3.4) * zoom
					pair(
						DeviceDrawing.iPodFront(device, width: width, height: height, scale: scale), DeviceDrawing.iPodSide(device, height: height, depth: depth, scale: scale),
						width: width, height: height, depth: depth
					)
				case "mac":
					if device.line.hasPrefix("macbook") {
						macBook(width: width, height: height, depth: depth, zoom: zoom)
					} else if device.line == "imac" {
						let scale = 206 / (width + depth) * zoom
						pair(
							DeviceDrawing.iMacFront(device, width: width, height: height, scale: scale), DeviceDrawing.iMacSide(depth: depth, height: height, scale: scale),
							width: width, height: height, depth: depth
						)
					} else {
						box(width: width, height: height, depth: depth, zoom: zoom)
					}
				default:
					EmptyView()
			}
		}
	}

	/// Front and side, or only a front for something the same all the way round.
	private func pair(_ front: DiagramArt, _ side: DiagramArt?, width: Double, height: Double, depth: Double) -> some View {
		DimensionedViews(
			front: front, side: side,
			width: side == nil && width == depth ? "⌀ \(formatted(width))" : formatted(width), height: formatted(height), depth: formatted(depth)
		)
	}

	// MARK: iPhone and iPad

	@ViewBuilder private func slab(width: Double, height: Double, depth: Double, zoom: CGFloat) -> some View {
		let scale = min(168 / height, 150 / width) * zoom
		if let front = DeviceDrawing.front(of: device, scale: scale) {
			pair(front, DeviceDrawing.side(of: device, height: height, depth: depth, scale: scale), width: width, height: height, depth: depth)
		}
	}

	@ViewBuilder private func folding(width: Double, height: Double, depth: Double, zoom: CGFloat) -> some View {
		let scale = 178 / width * zoom
		if let open = DeviceDrawing.front(of: device, scale: scale),
		   let closed = DeviceDrawing.front(of: device, scale: scale, state: .closed),
		   let closedWidth = device.number("widthClosed"), let closedHeight = device.number("heightClosed"), let closedDepth = device.number("depthClosed")
		{
			VStack(spacing: 18) {
				captioned("Open") {
					pair(open, DeviceDrawing.side(of: device, height: height, depth: depth, scale: scale), width: width, height: height, depth: depth)
				}
				captioned("Closed") {
					pair(closed, DeviceDrawing.side(of: device, height: closedHeight, depth: closedDepth, scale: scale, state: .closed), width: closedWidth, height: closedHeight, depth: closedDepth)
				}
			}
		}
	}

	private func captioned(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
		VStack(spacing: 8) {
			Text(title)
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
			content()
		}
	}

	// MARK: AirPods

	private var chargingCase: (width: Double, height: Double, depth: Double, weight: Double?)? {
		guard device.category == "airpods" else { return nil }
		return device.chargingCases?.lazy.compactMap { item in
			guard let width = item.specs["chargingCaseWidth"]?.value.number, let height = item.specs["chargingCaseHeight"]?.value.number,
			      let depth = item.specs["chargingCaseDepth"]?.value.number else { return nil }
			return (width, height, depth, item.specs["chargingCaseWeight"]?.value.number)
		}.first
	}

	@ViewBuilder private func airPods(width: Double, height: Double, depth: Double, zoom: CGFloat) -> some View {
		if device.line == "max" {
			let scale = 146 / height * zoom
			pair(
				DeviceDrawing.airPodsMaxFront(width: width, height: height, scale: scale), DeviceDrawing.airPodsMaxSide(device, width: depth, height: height, scale: scale),
				width: width, height: height, depth: depth
			)
		} else {
			// The buds and their case are drawn to the same scale.
			let scale = (chargingCase.map { min(196 / ($0.width + $0.depth), 100 / max(height, $0.height)) } ?? 100 / height) * zoom
			let buds = pair(
				DeviceDrawing.airPodFront(device, width: width, height: height, scale: scale), DeviceDrawing.airPodSide(device, width: depth, height: height, scale: scale),
				width: width, height: height, depth: depth
			)
			if let box = chargingCase {
				VStack(spacing: 18) {
					captioned("AirPod") { buds }
					captioned("Charging Case") {
						pair(
							DeviceDrawing.airPodsCase(device, width: box.width, height: box.height, isSide: false, scale: scale),
							DeviceDrawing.airPodsCase(device, width: box.depth, height: box.height, isSide: true, scale: scale),
							width: box.width, height: box.height, depth: box.depth
						)
					}
				}
			} else {
				buds
			}
		}
	}

	// MARK: HomeView

	@ViewBuilder private func homeView(width: Double, height: Double, depth: Double, zoom: CGFloat) -> some View {
		if device.line == "wall-mount" {
			let scale = 138 / height * zoom
			if let front = DeviceDrawing.homeViewFront(device, scale: scale) {
				pair(front, DeviceDrawing.homeViewWallSide(device, height: height, depth: depth, scale: scale), width: width, height: height, depth: depth)
			}
		} else {
			// The display tilts, so its height and depth change. Apple's sizes are the smallest they get.
			let scale = 204 / (width + DeviceDrawing.homeViewStand.depth) * zoom
			if let front = DeviceDrawing.homeViewFront(device, scale: scale) {
				DimensionedViews(
					front: front, side: DeviceDrawing.homeViewStandSide(scale: scale),
					width: formatted(width), height: "from \(formatted(height))", depth: "from \(formatted(depth))",
					note: "The display is \(formatted(DeviceDrawing.homeViewStand.displayThickness)) thick. Height and depth change as it tilts."
				)
			}
		}
	}

	// MARK: Macs and Apple TV

	/// The lid from the display's side, with the closed Mac's front edge below it.
	private func macBook(width: Double, height: Double, depth: Double, zoom: CGFloat) -> some View {
		let scale = 204 / width * zoom
		return Grid(horizontalSpacing: 7, verticalSpacing: 6) {
			GridRow {
				Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
				DimensionRule(label: formatted(width), length: width * scale, isVertical: false)
			}
			GridRow {
				DimensionRule(label: formatted(depth), length: depth * scale, isVertical: true)
					.gridColumnAlignment(.trailing)
				DiagramArtView(art: DeviceDrawing.macBookLid(device, width: width, depth: depth, scale: scale))
			}
			GridRow {
				DimensionRule(label: formatted(height), length: height * scale, isVertical: true)
				DiagramArtView(art: DeviceDrawing.macBookFrontEdge(device, width: width, height: height, scale: scale))
			}
			.padding(.top, 10)
		}
	}

	/// From above, then from the front.
	private func box(width: Double, height: Double, depth: Double, zoom: CGFloat) -> some View {
		let scale = 90 / width * zoom
		return HStack(alignment: .bottom, spacing: 20) {
			Grid(horizontalSpacing: 7, verticalSpacing: 6) {
				GridRow {
					Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
					DimensionRule(label: formatted(width), length: width * scale, isVertical: false)
				}
				GridRow {
					DimensionRule(label: formatted(depth), length: depth * scale, isVertical: true)
					DiagramArtView(art: DeviceDrawing.boxTop(device, width: width, depth: depth, scale: scale))
				}
			}
			HStack(spacing: 7) {
				DiagramArtView(art: DeviceDrawing.boxWithPorts(device, width: width, height: height, isBack: false, scale: scale))
				DimensionRule(label: formatted(height), length: height * scale, isVertical: true, isTrailing: true)
			}
		}
	}

	// MARK: Labels

	private func weightBadge(_ weight: Double, caseWeight: Double?) -> some View {
		HStack(spacing: 12) {
			HStack(spacing: 5) {
				Image(systemName: "scalemass")
					.imageScale(.small)
				Text(caseWeight == nil ? formatted(weight, unit: "g") : "AirPod \(formatted(weight, unit: "g"))")
			}
			if let caseWeight {
				Text(verbatim: "·")
					.foregroundStyle(.tertiary)
				Text("Case \(formatted(caseWeight, unit: "g"))")
			}
		}
		.font(.caption.monospacedDigit())
		.foregroundStyle(.secondary)
	}

	private func formatted(_ value: Double, unit: String = "mm") -> String {
		let (converted, displayUnit) = units.convert(value, from: unit)
		return "\(converted.formatted(.number.precision(.fractionLength(0 ... 2))))\u{00A0}\(displayUnit)"
	}
}

/// Up to two views of a device at one scale, with rules for width, height and depth.
private struct DimensionedViews: View {
	let front: DiagramArt
	let side: DiagramArt?
	let width: String
	let height: String
	let depth: String
	var note: String?

	var body: some View {
		VStack(spacing: 12) {
			Grid(horizontalSpacing: 7, verticalSpacing: 6) {
				GridRow {
					Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
					DimensionRule(label: width, length: front.size.width, isVertical: false)
					if let side {
						DimensionRule(label: depth, length: side.size.width, isVertical: false)
							.padding(.leading, 15)
					}
				}
				GridRow {
					DimensionRule(label: height, length: front.size.height, isVertical: true)
					DiagramArtView(art: front)
					if let side {
						DiagramArtView(art: side, showsDiagonal: false)
							.padding(.leading, 15)
					}
				}
			}
			if let note {
				Text(note)
					.font(.caption2)
					.foregroundStyle(.secondary)
					.multilineTextAlignment(.center)
			}
		}
	}
}

/// A measured length with a tick at each end.
private struct DimensionRule: View {
	let label: String
	let length: CGFloat
	let isVertical: Bool
	var isTrailing = false

	var body: some View {
		if isVertical {
			HStack(spacing: 5) {
				if !isTrailing { text }
				line.frame(width: 7, height: max(length, 3))
				if isTrailing { text }
			}
		} else {
			VStack(spacing: 4) {
				text
				line.frame(width: max(length, 3), height: 7)
			}
		}
	}

	private var text: some View {
		Text(label)
			.font(.caption2.monospacedDigit())
			.foregroundStyle(.secondary)
			.fixedSize()
	}

	private var line: some View {
		Canvas { context, size in
			let path = Path { path in
				if isVertical {
					path.addLines([CGPoint(x: size.width / 2, y: 0.5), CGPoint(x: size.width / 2, y: size.height - 0.5)])
					for y in [0.5, size.height - 0.5] { path.addLines([CGPoint(x: 0, y: y), CGPoint(x: size.width, y: y)]) }
				} else {
					path.addLines([CGPoint(x: 0.5, y: size.height / 2), CGPoint(x: size.width - 0.5, y: size.height / 2)])
					for x in [0.5, size.width - 0.5] { path.addLines([CGPoint(x: x, y: 0), CGPoint(x: x, y: size.height)]) }
				}
			}
			context.stroke(path, with: .color(.primary.opacity(0.32)), lineWidth: 1)
		}
	}
}
