import SwiftUI

/// Draws a schematic into a canvas.
struct ChipDiagramDrawing {
	let schematic: ChipSchematic
	let chip: ChipName
	/// The window's appearance, for the notes under the die.
	let isDark: Bool

	private var colours: [Color] { Self.colours(of: chip) }

	/// The chip each die is. An Ultra is two Max chips.
	private var dieChip: ChipName {
		schematic.package == nil ? chip : ChipName("\(chip.title) Max")
	}

	/// From the bottom left corner to the top right.
	private static func colours(of chip: ChipName) -> [Color] {
		let values: [UInt32] = switch (chip.family, chip.tier) {
			case ("M", .pro): [0x9BD6F2, 0x2F8BE4, 0x1C3FC4]
			case ("M", .max): [0xD9B4EC, 0x9B55DC, 0x6322CC]
			case ("M", .ultra): [0xF0C4B2, 0xB57FCB, 0x4A5CC8]
			case ("M", nil) where chip.number <= 2: [0xF2BE9A, 0xD58AC4, 0x6C9CF0]
			case ("M", nil) where chip.number >= 6: [0x9CE8C8, 0x17ACAE, 0x0C638C]
			case ("M", nil): [0x8FE0D2, 0x3E9DB2, 0x11628C]
			// The A chips are silver.
			default: [0xF2F2F4, 0xB4B7C0, 0x767A86]
		}
		return values.map { Color(chipHex: $0) }
	}

	private func shading(_ frame: CGRect, of chip: ChipName? = nil, opacity: Double = 1) -> GraphicsContext.Shading {
		.linearGradient(
			Gradient(colors: Self.colours(of: chip ?? self.chip).map { $0.opacity(opacity) }),
			startPoint: CGPoint(x: frame.minX, y: frame.maxY),
			endPoint: CGPoint(x: frame.maxX, y: frame.minY)
		)
	}

	private static let black = Color(chipHex: 0x06060A)

	func draw(in context: GraphicsContext, showsCallouts: Bool) {
		if let memory = schematic.memory { draw(memory, in: context) }
		if let package = schematic.package { draw(package, in: context) }
		for bridge in schematic.bridges where !bridge.isVertical && !bridge.isJoin { draw(bridge, in: context) }
		for die in schematic.dies { draw(die, in: context) }
		for bridge in schematic.bridges where bridge.isVertical { draw(bridge, in: context) }
		for bridge in schematic.bridges where bridge.isJoin { draw(join: bridge.frame, in: context) }
		if showsCallouts {
			for callout in schematic.callouts { draw(callout, in: context) }
		}
		drawNotes(in: context)
	}

	private func draw(_ die: ChipSchematic.Die, in context: GraphicsContext) {
		let outline = Path(roundedRect: die.frame, cornerRadius: 3)
		context.fill(outline, with: shading(die.frame, of: dieChip))
		var blocks = Path()
		var lines = Path()
		var missing = Path()
		var accents = Path()
		for cell in die.cells {
			blocks.addRect(cell.frame)
			if cell.isMissing {
				missing.addRect(cell.frame.insetBy(dx: 2, dy: 2))
				continue
			}
			lines.addPath(ChipCircuits.path(for: cell.pattern, in: cell.frame))
			if cell.hasAccent {
				accents.addRect(ChipSchematic.accent(in: cell.frame))
			}
		}
		if let box = die.nameBox { blocks.addRect(box) }
		context.fill(blocks, with: .color(Self.black))
		context.stroke(lines, with: shading(die.frame, of: dieChip, opacity: 0.75), lineWidth: 0.65)
		context.fill(accents, with: shading(die.frame, of: dieChip))
		context.stroke(missing, with: .color(.white.opacity(0.36)), style: StrokeStyle(lineWidth: 0.8, dash: [2.5, 2.5]))
		if let box = die.nameBox { drawName(of: dieChip, in: box, context: context) }
	}

	private func drawName(of chip: ChipName, in box: CGRect, isCentred: Bool = false, context: GraphicsContext) {
		let title = chip.tier.map { "\(chip.title) \($0.rawValue.uppercased())" } ?? chip.title
		var size = box.height * 0.56
		let unlimited = CGSize(width: 10000, height: 10000)
		func text(_ size: CGFloat) -> GraphicsContext.ResolvedText {
			context.resolve((BrandSymbol.showsAppleLogo ? Text("\(Image(systemName: "apple.logo"))\u{2009}\(title)") : Text(verbatim: title)).font(.system(size: size, weight: .semibold, design: .monospaced)).tracking(size * -0.03))
		}
		var name = text(size)
		let width = name.measure(in: unlimited).width
		let inset = min(box.width * 0.06, 10)
		let room = box.width - inset * 2
		if width > room {
			size *= room / width
			name = text(size)
		}
		name.shading = shading(box, of: chip)
		context.draw(name, at: CGPoint(x: isCentred ? box.midX : box.minX + inset, y: box.midY), anchor: isCentred ? .center : .leading)
	}

	/// A dark base ringed in the Ultra's colours, under both chips.
	private func draw(_ package: ChipSchematic.Package, in context: GraphicsContext) {
		let outline = Path(roundedRect: package.frame.insetBy(dx: 1.25, dy: 1.25), cornerRadius: 10)
		context.fill(outline, with: .color(Color(chipHex: 0x17161D)))
		context.stroke(outline, with: shading(package.frame), lineWidth: 2.5)
		for half in package.halves {
			let ring = Path(roundedRect: half, cornerRadius: 6)
			context.stroke(ring, with: shading(half, of: dieChip, opacity: 0.6), lineWidth: 1)
		}
		// Leading where there are lines coming in from above.
		let isCentred = package.halves.isEmpty
		let box = package.nameBox
		let height = schematic.titleSize * 2.3
		drawName(of: chip, in: CGRect(x: box.minX, y: box.midY - height / 2, width: box.width, height: height), isCentred: isCentred, context: context)
	}

	/// Many short wires crossing the gap, each ending in a contact on the edge of a chip.
	private func draw(join frame: CGRect, in context: GraphicsContext) {
		let pitch: CGFloat = frame.width > 220 ? 6 : 5
		let count = Int(frame.width / pitch)
		let start = frame.midX - pitch * CGFloat(count - 1) / 2
		var wires = Path()
		var pads = Path()
		for index in 0 ..< count {
			let x = start + pitch * CGFloat(index)
			wires.move(to: CGPoint(x: x, y: frame.minY))
			wires.addLine(to: CGPoint(x: x, y: frame.maxY))
			for y in [frame.minY, frame.maxY] {
				pads.addRect(CGRect(x: x - pitch * 0.32, y: y - 3, width: pitch * 0.64, height: 6))
			}
		}
		let colours = Gradient(colors: Self.colours(of: chip))
		let across = GraphicsContext.Shading.linearGradient(colours, startPoint: CGPoint(x: frame.minX, y: frame.midY), endPoint: CGPoint(x: frame.maxX, y: frame.midY))
		var glow = context
		glow.addFilter(.blur(radius: 5))
		glow.stroke(wires, with: across, lineWidth: 2.5)
		context.stroke(wires, with: across, lineWidth: 1.6)
		context.fill(pads, with: across)
	}

	/// A thin line from a block to its label. It's white on the die and the colour of the text off it.
	private func draw(_ callout: ChipSchematic.Callout, in context: GraphicsContext) {
		let isTop = callout.side == .top
		let edge = isTop ? CGPoint(x: callout.anchor.x, y: callout.edge) : CGPoint(x: callout.edge, y: callout.anchor.y)
		let width: CGFloat = callout.isEmphasised ? 1.8 : 1
		let ink = isDark ? Color.white : Color.black
		let accent = isDark ? colours[0] : colours[colours.count - 1]

		var outside = Path()
		outside.move(to: edge)
		if !isTop { outside.addLine(to: CGPoint(x: callout.turn, y: callout.anchor.y)) }
		outside.addLine(to: callout.end)
		context.stroke(outside, with: .color(callout.isEmphasised ? accent : ink.opacity(0.34)), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))

		var inside = Path()
		inside.move(to: callout.anchor)
		inside.addLine(to: edge)
		context.stroke(inside, with: .color(Self.black), lineWidth: width + 2)
		context.stroke(inside, with: .color(.white), lineWidth: width)
		let dot: CGFloat = callout.isEmphasised ? 6 : 4
		let circle = Path(ellipseIn: CGRect(x: callout.anchor.x - dot / 2, y: callout.anchor.y - dot / 2, width: dot, height: dot))
		context.stroke(circle, with: .color(Self.black), lineWidth: 2)
		context.fill(circle, with: .color(.white))

		let alignment: UnitPoint = switch callout.side {
			case .left: .topTrailing
			case .right: .topLeading
			case .top: .top
		}
		let x = switch callout.side {
			case .left: callout.frame.maxX
			case .right: callout.frame.minX
			case .top: callout.frame.midX
		}
		var y = callout.frame.minY
		for line in callout.titleLines {
			context.draw(
				Text(verbatim: line)
					.font(.system(size: schematic.titleSize, weight: callout.isEmphasised ? .bold : .semibold, design: .monospaced))
					.foregroundStyle(callout.isEmphasised ? accent : ink.opacity(0.92)),
				at: CGPoint(x: x, y: y), anchor: alignment
			)
			y += schematic.titleSize * 1.25
		}
		for line in callout.detailLines {
			context.draw(
				Text(verbatim: line)
					.font(.system(size: schematic.detailSize, weight: .medium, design: .monospaced))
					.foregroundStyle(ink.opacity(0.58)),
				at: CGPoint(x: x, y: y), anchor: alignment
			)
			y += schematic.detailSize * 1.25
		}
	}

	/// A pale, finely striped strip between two dies.
	private func draw(_ bridge: ChipSchematic.Bridge, in context: GraphicsContext) {
		let frame = bridge.isVertical ? bridge.frame.insetBy(dx: -1, dy: 0) : bridge.frame.insetBy(dx: 0, dy: -1)
		var glow = context
		glow.addFilter(.blur(radius: 6))
		glow.fill(Path(frame), with: .color(colours[0].opacity(0.55)))
		context.fill(
			Path(frame),
			with: .linearGradient(
				Gradient(colors: [Color.white, colours[0], Color.white, colours[1], Color.white]),
				startPoint: CGPoint(x: frame.minX, y: frame.minY),
				endPoint: bridge.isVertical ? CGPoint(x: frame.minX, y: frame.maxY) : CGPoint(x: frame.maxX, y: frame.minY)
			)
		)
		var stripes = Path()
		var position: CGFloat = 3
		while position < (bridge.isVertical ? frame.height : frame.width) - 2 {
			if bridge.isVertical {
				stripes.move(to: CGPoint(x: frame.minX, y: frame.minY + position))
				stripes.addLine(to: CGPoint(x: frame.maxX, y: frame.minY + position))
			} else {
				stripes.move(to: CGPoint(x: frame.minX + position, y: frame.minY))
				stripes.addLine(to: CGPoint(x: frame.minX + position, y: frame.maxY))
			}
			position += 3.5
		}
		context.stroke(stripes, with: .color(Self.black.opacity(0.45)), lineWidth: 1)
	}

	private func draw(_ memory: ChipSchematic.Memory, in context: GraphicsContext) {
		var wires = Path()
		var x = memory.wires.minX
		while x <= memory.wires.maxX {
			wires.move(to: CGPoint(x: x, y: memory.wires.minY - 1))
			wires.addLine(to: CGPoint(x: x, y: memory.wires.maxY + 1))
			x += 5
		}
		context.stroke(wires, with: shading(memory.wires.insetBy(dx: 0, dy: -20), opacity: 0.85), lineWidth: 1.2)

		let outline = Path(roundedRect: memory.frame, cornerRadius: 5)
		context.fill(outline, with: .linearGradient(
			Gradient(colors: [Color(chipHex: 0x2C2B32), Color(chipHex: 0x131318)]),
			startPoint: CGPoint(x: memory.frame.midX, y: memory.frame.minY),
			endPoint: CGPoint(x: memory.frame.midX, y: memory.frame.maxY)
		))
		context.stroke(outline, with: shading(memory.frame, opacity: 0.7), lineWidth: 1)
		let line = schematic.detailSize * 1.35
		let top = memory.frame.midY - line * CGFloat(memory.lines.count) / 2
		for (index, text) in memory.lines.enumerated() {
			context.draw(
				Text(verbatim: text)
					.font(.system(size: schematic.detailSize, weight: index == 0 ? .bold : .medium, design: .monospaced))
					.foregroundStyle(Color.white.opacity(index == 0 ? 1 : 0.78)),
				at: CGPoint(x: memory.frame.midX, y: top + line * (CGFloat(index) + 0.5))
			)
		}
	}

	private func drawNotes(in context: GraphicsContext) {
		let ink = isDark ? Color.white.opacity(0.62) : Color.black.opacity(0.6)
		let size = schematic.noteSize
		for note in schematic.notes {
			context.draw(
				Text(verbatim: note.text).font(.system(size: size, weight: .medium, design: .monospaced)).foregroundStyle(ink),
				at: note.origin,
				anchor: .topLeading
			)
		}
	}
}
