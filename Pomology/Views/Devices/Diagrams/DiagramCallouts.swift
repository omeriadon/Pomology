import SwiftUI

/// A label pointing at part of a drawing. Its points are in the drawing's own coordinates.
nonisolated struct DiagramCallout: Identifiable {
	enum Side { case left, right }

	/// Which way the line leaves the part. The label is always beside the drawing.
	enum Exit { case sideways, up, down }

	let id: String
	let title: String
	var detail: String?
	var symbols: [HardwareSymbol] = []
	/// More than one when a label covers several parts, like a pair of volume buttons.
	let points: [CGPoint]
	let side: Side
	var exit: Exit = .sideways
	/// Marks where the line starts, for a part too small to see where it ends.
	var hasDot = false
}

/// A drawing with labels on each side. Lines run straight out from the part before they turn, so they never cut across the device.
struct CalloutDiagram<Parts: View>: View {
	let art: DiagramArt
	let callouts: [DiagramCallout]
	var showsDiagonal = true
	var fade: DiagramFade?
	/// Between the drawing and its labels, where the lines turn.
	var gap: CGFloat = 26
	/// Views over the drawing, such as parts that can be tapped, in its own coordinates.
	@ViewBuilder var parts: Parts
	/// How far the lines run before turning, so they clear buttons and camera bumps.
	private var stub: CGFloat { 7 }

	var body: some View {
		CalloutLayout(artSize: art.size, callouts: callouts, gap: gap) {
			DiagramArtView(art: art, showsDiagonal: showsDiagonal)
				.modifier(FadeModifier(fade: fade))
				.overlay(alignment: .topLeading) { parts }
				.anchorPreference(key: DiagramFrames.self, value: .bounds) { [DiagramFrames.art: $0] }
			ForEach(callouts) { callout in
				DiagramCalloutLabel(title: callout.title, detail: callout.detail, symbols: callout.symbols, side: callout.side)
					.anchorPreference(key: DiagramFrames.self, value: .bounds) { [callout.id: $0] }
			}
		}
		.overlayPreferenceValue(DiagramFrames.self) { frames in
			GeometryReader { geometry in
				if let artAnchor = frames[DiagramFrames.art] {
					let artFrame = geometry[artAnchor]
					ForEach(callouts) { callout in
						if let anchor = frames[callout.id] {
							line(for: callout, art: artFrame, label: geometry[anchor])
								.stroke(.primary.opacity(0.3), style: StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round))
							if callout.hasDot {
								ForEach(callout.points.indices, id: \.self) { index in
									Circle()
										.fill(.primary.opacity(0.5))
										.frame(width: 3, height: 3)
										.position(x: artFrame.minX + callout.points[index].x, y: artFrame.minY + callout.points[index].y)
								}
							}
						}
					}
				}
			}
			.allowsHitTesting(false)
			.accessibilityHidden(true)
		}
	}

	/// How many labels leaving the same way on the same side are closer to the edge, so their lines run at different heights.
	private func lane(of callout: DiagramCallout) -> CGFloat {
		CalloutLayout.lane(of: callout, in: callouts)
	}

	private func line(for callout: DiagramCallout, art: CGRect, label: CGRect) -> Path {
		let isLeft = callout.side == .left
		let outward: CGFloat = isLeft ? -1 : 1
		let points = callout.points.map { CGPoint(x: art.minX + $0.x, y: art.minY + $0.y) }
		var end = CGPoint(x: isLeft ? label.maxX + 5 : label.minX - 5, y: label.midY)
		// A label within a pixel or two of level gets a level line.
		if callout.exit == .sideways {
			let middle = points.map(\.y).reduce(0, +) / CGFloat(points.count)
			if abs(middle - end.y) < 2 { end.y = middle }
		}
		let turn = (isLeft ? art.minX : art.maxX) + outward * stub
		return Path { path in
			switch callout.exit {
				case .sideways:
					let middle = points.map(\.y).reduce(0, +) / CGFloat(points.count)
					if points.count > 1 {
						// A bracket joins the parts.
						let spine = turn - outward * 1.5
						for point in points {
							path.move(to: point)
							path.addLine(to: CGPoint(x: spine, y: point.y))
						}
						path.move(to: CGPoint(x: spine, y: points.map(\.y).min() ?? middle))
						path.addLine(to: CGPoint(x: spine, y: points.map(\.y).max() ?? middle))
						path.move(to: CGPoint(x: spine, y: middle))
						path.addLine(to: end)
					} else {
						path.move(to: points[0])
						if (turn - points[0].x) * outward > 0 { path.addLine(to: CGPoint(x: turn, y: middle)) }
						path.addLine(to: end)
					}
				case .up, .down:
					let level = callout.exit == .up
						? art.minY - CalloutLayout.level(lane(of: callout))
						: art.maxY + CalloutLayout.level(lane(of: callout))
					for point in points {
						path.move(to: point)
						path.addLine(to: CGPoint(x: point.x, y: level))
					}
					let inner = isLeft ? points.map(\.x).max() : points.map(\.x).min()
					path.move(to: CGPoint(x: inner ?? turn, y: level))
					path.addLine(to: CGPoint(x: turn, y: level))
					path.addLine(to: end)
			}
		}
	}
}

extension CalloutDiagram where Parts == EmptyView {
	init(art: DiagramArt, callouts: [DiagramCallout], showsDiagonal: Bool = true, fade: DiagramFade? = nil, gap: CGFloat = 26) {
		self.init(art: art, callouts: callouts, showsDiagonal: showsDiagonal, fade: fade, gap: gap) { EmptyView() }
	}
}

/// The space a drawing and its labels take. Labels sit level with what they point at where they fit, and move apart where they don't.
private struct CalloutLayout: Layout {
	let artSize: CGSize
	let callouts: [DiagramCallout]
	let gap: CGFloat
	private let spacing: CGFloat = 9

	/// How far above or below the drawing a line runs.
	static func level(_ lane: CGFloat) -> CGFloat { 11 + lane * 7 }

	static func lane(of callout: DiagramCallout, in callouts: [DiagramCallout]) -> CGFloat {
		func reach(_ other: DiagramCallout) -> CGFloat {
			let across = other.points.map(\.x)
			return other.side == .left ? across.min() ?? 0 : -(across.max() ?? 0)
		}
		return CGFloat(callouts.count { $0.exit == callout.exit && $0.side == callout.side && reach($0) < reach(callout) })
	}

	private struct Plan {
		var size = CGSize.zero
		var art = CGPoint.zero
		var labels: [CGRect] = []
	}

	private func plan(width: CGFloat, subviews: Subviews) -> Plan {
		let hasLeft = callouts.contains { $0.side == .left }, hasRight = callouts.contains { $0.side == .right }
		let sides = CGFloat((hasLeft ? 1 : 0) + (hasRight ? 1 : 0))
		let column = max((width - artSize.width) / max(sides, 1) - gap, 40)
		let sizes = callouts.indices.map { subviews[$0 + 1].sizeThatFits(ProposedViewSize(width: column, height: nil)) }

		func widest(_ side: DiagramCallout.Side) -> CGFloat {
			callouts.indices.filter { callouts[$0].side == side }.map { sizes[$0].width + gap }.max() ?? 0
		}
		let left = widest(.left), right = widest(.right)
		// Centred on the drawing when there's room, so it lines up with the diagrams above and below.
		let artX = hasLeft && hasRight
			? min(max((width - artSize.width) / 2, left), max(width - artSize.width - right, left))
			: (width - artSize.width - left - right) / 2 + left

		var middles = [CGFloat](repeating: 0, count: callouts.count)
		for side in [DiagramCallout.Side.left, .right] {
			let wanted = callouts.indices.filter { callouts[$0].side == side }
				.map { (index: $0, y: target(callouts[$0]), height: sizes[$0].height) }
				.sorted { $0.y < $1.y }
			for (index, y) in spread(wanted) { middles[index] = y }
		}
		let hasUp = callouts.contains { $0.exit == .up }, hasDown = callouts.contains { $0.exit == .down }
		let top = min(hasUp ? -14 : -3, callouts.indices.map { middles[$0] - sizes[$0].height / 2 }.min() ?? 0)
		let bottom = max(artSize.height + (hasDown ? 14 : 3), callouts.indices.map { middles[$0] + sizes[$0].height / 2 }.max() ?? 0)

		var plan = Plan()
		plan.size = CGSize(width: width, height: bottom - top)
		plan.art = CGPoint(x: artX, y: -top)
		plan.labels = callouts.indices.map { index in
			let x = callouts[index].side == .left ? artX - gap - sizes[index].width : artX + artSize.width + gap
			return CGRect(origin: CGPoint(x: x, y: middles[index] - sizes[index].height / 2 - top), size: sizes[index])
		}
		return plan
	}

	private func target(_ callout: DiagramCallout) -> CGFloat {
		switch callout.exit {
			case .sideways: callout.points.map(\.y).reduce(0, +) / CGFloat(max(callout.points.count, 1))
			case .up: -Self.level(Self.lane(of: callout, in: callouts))
			case .down: artSize.height + Self.level(Self.lane(of: callout, in: callouts))
		}
	}

	/// Moves labels apart just enough not to touch, keeping each group centred on what it points at.
	private func spread(_ wanted: [(index: Int, y: CGFloat, height: CGFloat)]) -> [(Int, CGFloat)] {
		struct Block {
			var members: [(index: Int, offset: CGFloat)]
			var sum: CGFloat
			var length: CGFloat
			var start: CGFloat { sum / CGFloat(members.count) }
		}
		var blocks: [Block] = []
		for item in wanted {
			let half = item.height / 2
			var block = Block(members: [(item.index, half)], sum: item.y - half, length: item.height)
			while let previous = blocks.last, previous.start + previous.length + spacing > block.start {
				blocks.removeLast()
				let shift = previous.length + spacing
				block = Block(
					members: previous.members + block.members.map { ($0.index, $0.offset + shift) },
					sum: previous.sum + block.sum - shift * CGFloat(block.members.count),
					length: shift + block.length
				)
			}
			blocks.append(block)
		}
		return blocks.flatMap { block in block.members.map { ($0.index, block.start + $0.offset) } }
	}

	func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
		plan(width: proposal.replacingUnspecifiedDimensions(by: CGSize(width: 320, height: 0)).width, subviews: subviews).size
	}

	func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
		let plan = plan(width: bounds.width, subviews: subviews)
		subviews[0].place(at: CGPoint(x: bounds.minX + plan.art.x, y: bounds.minY + plan.art.y), proposal: ProposedViewSize(artSize))
		for (index, frame) in plan.labels.enumerated() {
			subviews[index + 1].place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
		}
	}
}

// MARK: Faces with ports

/// A face with its ports towards the reader. Lines drop straight down to a label on their own row, so ports side by side stay easy to tell apart.
struct PortFaceDiagram: View {
	/// A label under the face, or beside it for a port in the edge.
	nonisolated struct Port: Identifiable {
		let id: String
		let title: String
		var detail: String?
		let symbol: HardwareSymbol
		let point: CGPoint
		var side: DiagramCallout.Side
		var isBeside = false
	}

	let art: DiagramArt
	let ports: [Port]
	var showsDiagonal = false

	var body: some View {
		PortFaceLayout(artSize: art.size, ports: ports) {
			DiagramArtView(art: art, showsDiagonal: showsDiagonal)
				.anchorPreference(key: DiagramFrames.self, value: .bounds) { [DiagramFrames.art: $0] }
			ForEach(ports) { port in
				DiagramCalloutLabel(title: port.title, detail: port.detail, symbols: [port.symbol], side: port.side)
					.anchorPreference(key: DiagramFrames.self, value: .bounds) { [port.id: $0] }
			}
		}
		.overlayPreferenceValue(DiagramFrames.self) { frames in
			GeometryReader { geometry in
				if let artAnchor = frames[DiagramFrames.art] {
					let artFrame = geometry[artAnchor]
					Path { path in
						for port in ports {
							guard let anchor = frames[port.id] else { continue }
							let label = geometry[anchor]
							let start = CGPoint(x: artFrame.minX + port.point.x, y: artFrame.minY + port.point.y)
							let end = CGPoint(x: port.side == .left ? label.maxX + 5 : label.minX - 5, y: label.midY)
							path.move(to: start)
							if !port.isBeside {
								// A rounded turn onto the label's row.
								let outward: CGFloat = port.side == .left ? -1 : 1
								let turn = min(4, abs(end.x - start.x))
								path.addLine(to: CGPoint(x: start.x, y: end.y - turn))
								path.addQuadCurve(to: CGPoint(x: start.x + outward * turn, y: end.y), control: CGPoint(x: start.x, y: end.y))
							}
							path.addLine(to: end)
						}
					}
					.stroke(.primary.opacity(0.3), style: StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round))
				}
			}
			.allowsHitTesting(false)
			.accessibilityHidden(true)
		}
	}
}

private struct PortFaceLayout: Layout {
	let artSize: CGSize
	let ports: [PortFaceDiagram.Port]
	private let gap: CGFloat = 12
	private let spacing: CGFloat = 6

	private func plan(width: CGFloat, subviews: Subviews) -> (height: CGFloat, artX: CGFloat, labels: [CGRect]) {
		// Longer labels can wrap, so they don't take the space from the other side.
		let ideal = ports.indices.map { min(subviews[$0 + 1].sizeThatFits(.unspecified).width, 92) }
		func overhang(_ index: Int) -> CGFloat {
			let port = ports[index]
			return port.side == .left ? ideal[index] + gap - port.point.x : port.point.x + gap + ideal[index] - artSize.width
		}
		let left = max(ports.indices.filter { ports[$0].side == .left }.map(overhang).max() ?? 0, 0)
		let right = max(ports.indices.filter { ports[$0].side == .right }.map(overhang).max() ?? 0, 0)
		let room = max(width - artSize.width, 0)
		// Centred, unless the labels on one side need more of the space.
		let artX: CGFloat = if left + right > room {
			room * left / max(left + right, 1)
		} else {
			min(max(room / 2, left), room - right)
		}

		var labels = [CGRect](repeating: .zero, count: ports.count)
		var bottom = artSize.height
		for side in [DiagramCallout.Side.left, .right] {
			// The port nearest the outside gets the top row, so no line crosses a label.
			let order = ports.indices.filter { ports[$0].side == side && !ports[$0].isBeside }
				.sorted { side == .left ? ports[$0].point.x < ports[$1].point.x : ports[$0].point.x > ports[$1].point.x }
			var y = artSize.height + 11
			for index in order {
				let x = artX + ports[index].point.x
				let available = max(side == .left ? x - gap : width - x - gap, 30)
				let size = subviews[index + 1].sizeThatFits(ProposedViewSize(width: available, height: nil))
				labels[index] = CGRect(x: side == .left ? x - gap - size.width : x + gap, y: y, width: size.width, height: size.height)
				y += size.height + spacing
				bottom = max(bottom, labels[index].maxY)
			}
		}
		for index in ports.indices where ports[index].isBeside {
			let port = ports[index]
			let x = artX + port.point.x
			let available = max(port.side == .left ? x - gap - 6 : width - x - gap - 6, 30)
			let size = subviews[index + 1].sizeThatFits(ProposedViewSize(width: available, height: nil))
			labels[index] = CGRect(x: port.side == .left ? x - gap - 6 - size.width : x + gap + 6, y: port.point.y - size.height / 2, width: size.width, height: size.height)
		}
		return (bottom, artX, labels)
	}

	func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
		let width = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 320, height: 0)).width
		return CGSize(width: width, height: plan(width: width, subviews: subviews).height)
	}

	func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
		let plan = plan(width: bounds.width, subviews: subviews)
		subviews[0].place(at: CGPoint(x: bounds.minX + plan.artX, y: bounds.minY), proposal: ProposedViewSize(artSize))
		for (index, frame) in plan.labels.enumerated() {
			subviews[index + 1].place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
		}
	}
}

// MARK: Shared parts

/// Where the drawing and each label ended up, for the lines between them.
private struct DiagramFrames: PreferenceKey {
	static let art = "diagram.art"
	static let defaultValue: [String: Anchor<CGRect>] = [:]

	static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
		value.merge(nextValue()) { $1 }
	}
}

/// Edges where a drawing fades out, because only part of the device is shown.
struct DiagramFade {
	var bottom = true
	var leading = false
	var trailing = false
}

struct FadeModifier: ViewModifier {
	let fade: DiagramFade?

	func body(content: Content) -> some View {
		if let fade {
			content
				.mask {
					LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: fade.bottom ? 0.62 : 1), .init(color: fade.bottom ? .clear : .black, location: 1)], startPoint: .top, endPoint: .bottom)
						.padding(.horizontal, -16)
						.padding(.top, -16)
				}
				.mask {
					LinearGradient(stops: [
						.init(color: fade.leading ? .clear : .black, location: 0), .init(color: .black, location: fade.leading ? 0.3 : 0),
						.init(color: .black, location: fade.trailing ? 0.7 : 1), .init(color: fade.trailing ? .clear : .black, location: 1),
					], startPoint: .leading, endPoint: .trailing)
						.padding(.leading, fade.leading ? 0 : -16)
						.padding(.trailing, fade.trailing ? 0 : -16)
						.padding(.vertical, -16)
				}
		} else {
			content
		}
	}
}

/// A label with its symbols nearest the drawing.
struct DiagramCalloutLabel: View {
	let title: String
	var detail: String?
	var symbols: [HardwareSymbol] = []
	let side: DiagramCallout.Side

	var body: some View {
		HStack(spacing: 5) {
			if side == .right { icons }
			VStack(alignment: side == .left ? .trailing : .leading, spacing: 1) {
				Text(title)
					.font(.caption2.weight(.medium))
				if let detail {
					Text(detail)
						.font(.system(size: 9))
						.foregroundStyle(.secondary)
				}
			}
			.multilineTextAlignment(side == .left ? .trailing : .leading)
			.fixedSize(horizontal: false, vertical: true)
			if side == .left { icons }
		}
		.accessibilityElement(children: .combine)
	}

	@ViewBuilder private var icons: some View {
		if !symbols.isEmpty {
			HStack(spacing: 2) {
				ForEach(symbols, id: \.self) { symbol in
					switch symbol {
						case let .system(name):
							Image(systemName: name)
						case let .custom(name):
							Image(name)
						case let .systemPair(first, second):
							Image(systemName: first)
							Image(systemName: second)
					}
				}
			}
			.font(.caption)
			.imageScale(.small)
			.foregroundStyle(.secondary)
			.accessibilityHidden(true)
		}
	}
}

/// The rounded panel behind every diagram. It draws larger where there's room for it.
struct DiagramPanel<Content: View>: View {
	@ViewBuilder let content: (CGFloat) -> Content

	var body: some View {
		ViewThatFits(in: .horizontal) {
			content(1.4)
				.frame(minWidth: 500, idealWidth: 500, maxWidth: .infinity)
			content(1)
				.frame(maxWidth: .infinity)
		}
		.padding(.horizontal, 12)
		.padding(.vertical, 18)
		.background(.quaternary.opacity(0.45), in: .rect(cornerRadius: 18, style: .continuous))
	}
}
