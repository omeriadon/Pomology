import SwiftUI

/// Draws a schematic into a canvas.
struct ChipDiagramDrawing {
	let schematic: ChipSchematic
	let chip: ChipName
	/// The window's appearance, for the notes under the die.
	let isDark: Bool

	/// From the bottom left corner to the top right.
	private var colours: [Color] {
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

	private func shading(_ frame: CGRect, opacity: Double = 1) -> GraphicsContext.Shading {
		.linearGradient(
			Gradient(colors: colours.map { $0.opacity(opacity) }),
			startPoint: CGPoint(x: frame.minX, y: frame.maxY),
			endPoint: CGPoint(x: frame.maxX, y: frame.minY)
		)
	}

	private static let black = Color(chipHex: 0x06060A)

	func draw(in context: GraphicsContext) {
		if let memory = schematic.memory { draw(memory, in: context) }
		for bridge in schematic.bridges where !bridge.isVertical { draw(bridge, in: context) }
		for die in schematic.dies { draw(die, in: context) }
		for bridge in schematic.bridges where bridge.isVertical { draw(bridge, in: context) }
		for die in schematic.dies {
			for label in die.labels { draw(label, on: die.frame, in: context) }
		}
		drawNotes(in: context)
	}

	private func draw(_ die: ChipSchematic.Die, in context: GraphicsContext) {
		let outline = Path(roundedRect: die.frame, cornerRadius: 3)
		context.fill(outline, with: shading(die.frame))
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
				let side = max(2.5, min(cell.frame.width * 0.3, cell.frame.height * 0.14))
				accents.addRect(CGRect(x: cell.frame.midX - side / 2, y: cell.frame.minY + cell.frame.height * 0.74 - side / 2, width: side, height: side))
			}
		}
		if let box = die.nameBox { blocks.addRect(box) }
		context.fill(blocks, with: .color(Self.black))
		context.stroke(lines, with: shading(die.frame, opacity: 0.75), lineWidth: 0.65)
		context.fill(accents, with: shading(die.frame))
		context.stroke(missing, with: .color(.white.opacity(0.36)), style: StrokeStyle(lineWidth: 0.8, dash: [2.5, 2.5]))
		if let box = die.nameBox { drawName(in: box, context: context) }
	}

	private func drawName(in box: CGRect, context: GraphicsContext) {
		let title = chip.tier.map { "\(chip.title) \($0.rawValue.uppercased())" } ?? chip.title
		var size = box.height * 0.56
		let unlimited = CGSize(width: 10000, height: 10000)
		func text(_ size: CGFloat) -> GraphicsContext.ResolvedText {
			context.resolve(Text("\(Image(systemName: "apple.logo"))\u{2009}\(title)").font(.system(size: size, weight: .semibold, design: .monospaced)).tracking(size * -0.03))
		}
		var name = text(size)
		let width = name.measure(in: unlimited).width
		let inset = min(box.width * 0.06, 10)
		let room = box.width - inset * 2
		if width > room {
			size *= room / width
			name = text(size)
		}
		name.shading = shading(box)
		context.draw(name, at: CGPoint(x: box.minX + inset, y: box.midY), anchor: .leading)
	}

	/// White text on a black plate, so it never crosses the fine lines.
	private func draw(_ label: ChipSchematic.Label, on die: CGRect, in context: GraphicsContext) {
		let longest = label.lines.map(\.count).max() ?? 0
		let line = label.size * 1.25
		let plate = CGRect(
			x: label.frame.midX - (CGFloat(longest) * label.size * ChipSchematic.advance + 6) / 2,
			y: label.frame.midY - (CGFloat(label.lines.count) * line + 3) / 2,
			width: CGFloat(longest) * label.size * ChipSchematic.advance + 6,
			height: CGFloat(label.lines.count) * line + 3
		)
		let outline = Path(roundedRect: plate, cornerRadius: 3)
		context.fill(outline, with: .color(Self.black))
		context.stroke(outline, with: shading(die, opacity: 0.75), lineWidth: 0.8)
		for (index, text) in label.lines.enumerated() {
			context.draw(
				Text(verbatim: text)
					.font(.system(size: label.size, weight: index == 0 ? .bold : .medium, design: .monospaced))
					.foregroundStyle(Color.white.opacity(index == 0 ? 1 : 0.78)),
				at: CGPoint(x: plate.midX, y: plate.minY + 1.5 + line * (CGFloat(index) + 0.5))
			)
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

		var turned = context
		turned.translateBy(x: frame.midX, y: frame.midY)
		if bridge.isVertical { turned.rotate(by: .degrees(-90)) }
		let room = bridge.isVertical ? frame.height : frame.width
		let thickness = bridge.isVertical ? frame.width : frame.height
		let size = min(schematic.textSize * 1.15, thickness * 0.55, (room - 16) / (CGFloat(bridge.title.count) * ChipSchematic.advance))
		let width = CGFloat(bridge.title.count) * size * ChipSchematic.advance + 14
		let plate = CGRect(x: -width / 2, y: -(size * 1.5) / 2, width: width, height: size * 1.5)
		turned.fill(Path(roundedRect: plate, cornerRadius: plate.height / 2), with: .color(Self.black))
		turned.draw(
			Text(verbatim: bridge.title).font(.system(size: size, weight: .bold, design: .monospaced)).foregroundStyle(Color.white),
			at: .zero
		)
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
		let line = schematic.textSize * 1.35
		let top = memory.frame.midY - line * CGFloat(memory.lines.count) / 2
		for (index, text) in memory.lines.enumerated() {
			context.draw(
				Text(verbatim: text)
					.font(.system(size: schematic.textSize, weight: index == 0 ? .bold : .medium, design: .monospaced))
					.foregroundStyle(Color.white.opacity(index == 0 ? 1 : 0.78)),
				at: CGPoint(x: memory.frame.midX, y: top + line * (CGFloat(index) + 0.5))
			)
		}
	}

	private func drawNotes(in context: GraphicsContext) {
		let ink = isDark ? Color.white.opacity(0.62) : Color.black.opacity(0.6)
		let size = schematic.noteSize
		for note in schematic.notes {
			var x = note.origin.x
			if note.hasAccent {
				let square = CGRect(x: x, y: note.origin.y + size * 0.2, width: size * 0.75, height: size * 0.75)
				context.fill(Path(square.insetBy(dx: -1.5, dy: -1.5)), with: .color(Self.black))
				context.fill(Path(square.insetBy(dx: 1, dy: 1)), with: shading(square))
				x += size * 1.2
			}
			context.draw(
				Text(verbatim: note.text).font(.system(size: size, weight: .medium, design: .monospaced)).foregroundStyle(ink),
				at: CGPoint(x: x, y: note.origin.y),
				anchor: .topLeading
			)
		}
	}
}
