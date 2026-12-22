import CoreGraphics
import Foundation

/// Where everything goes in a chip diagram, worked out from the specs and a width. It's a drawing of what's
/// in the chip, not of where Apple put it.
nonisolated struct ChipSchematic {
	enum Pattern {
		case tallCore, mediumCore, wideCore, gpu, neural
		case media, display, thunderbolt, usb, enclave, imageSignal, storage, motion, memoryController
	}

	struct Cell {
		var frame: CGRect
		let pattern: Pattern
		/// A core this version doesn't have.
		var isMissing = false
		/// A GPU core with a Neural Accelerator in it.
		var hasAccent = false
	}

	struct Die {
		var frame: CGRect
		var cells: [Cell] = []
		var nameBox: CGRect?
		var labels: [Label] = []
	}

	struct Label {
		var frame: CGRect
		var lines: [String]
		var size: CGFloat
	}

	struct Bridge {
		let frame: CGRect
		let title: String
		/// Standing up, between two dies side by side.
		let isVertical: Bool
	}

	struct Memory {
		let frame: CGRect
		/// Where the wires from the die above start and end.
		let wires: CGRect
		let lines: [String]
	}

	struct Note {
		var origin: CGPoint
		let text: String
		/// Draws the Neural Accelerator mark before it.
		var hasAccent = false
	}

	/// The width of a monospaced character, as a share of the font size.
	static let advance: CGFloat = 0.62

	private(set) var size = CGSize.zero
	private(set) var dies: [Die] = []
	private(set) var bridges: [Bridge] = []
	private(set) var memory: Memory?
	private(set) var notes: [Note] = []
	private(set) var textSize: CGFloat = 10
	private(set) var noteSize: CGFloat = 10
	private(set) var frameWidth: CGFloat = 6
	private(set) var gutter: CGFloat = 2

	private let configuration: ChipConfiguration
	private let capacity: ChipCapacity
	private let isCompact: Bool
	/// The short codes used where a name didn't fit, with what they stand for.
	private var codes: [(code: String, name: String)] = []

	private var dieLayout: String? { configuration.text("dieLayout") }
	private var dieCount: Int {
		switch dieLayout {
			case "Two Max dies", "Two dies": 2
			case "Four dies": 4
			default: 1
		}
	}

	/// How many dies share the CPU, GPU and Neural Engine cores.
	private var shares: Int {
		switch dieLayout {
			case "Two Max dies", "Four dies": 2
			default: 1
		}
	}

	init(configuration: ChipConfiguration, capacity: ChipCapacity, width: CGFloat, textScale: CGFloat, isCompact: Bool) {
		self.configuration = configuration
		self.capacity = capacity
		self.isCompact = isCompact
		let width = max(width, 120)
		let roomy: CGFloat = width > 450 ? 1.12 : 1
		textSize = (isCompact ? 9 : 10) * min(textScale, 1.6) * roomy
		noteSize = 10 * min(textScale, 2.4)

		let limit: CGFloat = switch dieCount {
			case 1: isCompact ? 230 : (capacity.gpu > 20 ? 520 : 440)
			case _ where dieLayout == "Two Max dies": isCompact ? 210 : 440
			default: isCompact ? 320 : 580
		}
		let span = min(width, limit)
		let left = (width - span) / 2
		frameWidth = max(3.5, span * (dieCount == 1 ? 0.022 : 0.015))
		gutter = max(1.5, span * 0.006)

		let bottom: CGFloat
		switch dieLayout {
			case "Two Max dies":
				let height = span * 0.86
				let bridge = max(isCompact ? 18 : 30, textSize * 2.6)
				dies.append(wholeDie(CGRect(x: left, y: 0, width: span, height: height)))
				let lower = CGRect(x: left, y: height + bridge, width: span, height: height)
				dies.append(mirrored(wholeDie(lower)))
				bridges.append(Bridge(frame: CGRect(x: left + span * 0.04, y: height, width: span * 0.92, height: bridge), title: configuration.text("interconnect") ?? "", isVertical: false))
				bottom = lower.maxY
			case "Two dies":
				bottom = pair(x: left, y: 0, width: span).maxY
			case "Four dies":
				let upper = pair(x: left, y: 0, width: span)
				let bridge = max(isCompact ? 18 : 30, textSize * 2.6)
				let count = dies.count
				let lower = pair(x: left, y: upper.maxY + bridge, width: span)
				for index in count ..< dies.count {
					dies[index] = mirrored(dies[index], in: lower)
				}
				bridges.append(Bridge(frame: CGRect(x: left + span * 0.04, y: upper.maxY, width: span * 0.92, height: bridge), title: configuration.text("interconnect") ?? "", isVertical: false))
				bottom = lower.maxY
			default:
				let isSquare = !isCompact || capacity.gpu > 0
				dies.append(wholeDie(CGRect(x: left, y: 0, width: span, height: isSquare ? span : span * 0.8)))
				bottom = span
		}

		var y = bottom
		if !isCompact {
			y = addMemory(left: left, width: span, y: y)
		}
		y = addNotes(left: 0, width: width, y: y)
		size = CGSize(width: width, height: ceil(y))
	}
}

// MARK: - Dies

private nonisolated extension ChipSchematic {
	/// A die holding everything, as on a chip made of one.
	mutating func wholeDie(_ frame: CGRect) -> Die {
		var die = Die(frame: frame)
		let inside = frame.insetBy(dx: frameWidth, dy: frameWidth)
		let gpu = share(capacity.gpu)
		let others = otherBlocks()
		let hasRight = gpu > 0 || !others.isEmpty
		let leftShare: CGFloat = !hasRight ? 1 : gpu > 30 ? 0.36 : gpu > 20 ? 0.41 : gpu > 12 ? 0.44 : 0.5
		let leftWidth = hasRight ? (inside.width - gutter) * leftShare : inside.width
		processors(in: CGRect(x: inside.minX, y: inside.minY, width: leftWidth, height: inside.height), of: &die)

		guard hasRight else { return die }
		let right = CGRect(x: inside.minX + leftWidth + gutter, y: inside.minY, width: inside.width - leftWidth - gutter, height: inside.height)
		var gpuHeight: CGFloat = 0
		if gpu > 0 {
			let most: CGFloat = gpu > 30 ? 0.68 : gpu > 20 ? 0.64 : gpu > 12 ? 0.6 : 0.56
			gpuHeight = others.isEmpty ? right.height : right.height * most
			graphics(in: CGRect(x: right.minX, y: right.minY, width: right.width, height: gpuHeight), of: &die)
		}
		if !others.isEmpty {
			let top = gpu > 0 ? right.minY + gpuHeight + gutter : right.minY
			blocks(others, in: CGRect(x: right.minX, y: top, width: right.width, height: right.maxY - top), of: &die)
		}
		return die
	}

	/// A CPU die and a GPU die side by side, joined down the middle. Returns the space they take.
	mutating func pair(x: CGFloat, y: CGFloat, width: CGFloat) -> CGRect {
		let bridge = max(isCompact ? 14 : 20, textSize * 1.9)
		let height = width * (dieLayout == "Four dies" ? 0.8 : 0.9)
		let first = (width - bridge) * 0.44

		var cpu = Die(frame: CGRect(x: x, y: y, width: first, height: height))
		let inside = cpu.frame.insetBy(dx: frameWidth, dy: frameWidth)
		let connections = otherBlocks().filter { $0.pattern == .thunderbolt || $0.pattern == .usb }
		let extra = connections.isEmpty ? 0 : inside.height * 0.13
		processors(in: CGRect(x: inside.minX, y: inside.minY, width: inside.width, height: inside.height - (extra > 0 ? extra + gutter : 0)), of: &cpu)
		if extra > 0 {
			blocks(connections, in: CGRect(x: inside.minX, y: inside.maxY - extra, width: inside.width, height: extra), of: &cpu)
		}

		var gpu = Die(frame: CGRect(x: x + first + bridge, y: y, width: width - first - bridge, height: height))
		let body = gpu.frame.insetBy(dx: frameWidth, dy: frameWidth)
		var others = otherBlocks().filter { $0.pattern == .media || $0.pattern == .display }
		if configuration.number("memoryBandwidth") != nil || configuration.number("maxMemory") != nil {
			others.append(Block(pattern: .memoryController, name: "Memory Controllers", short: "Memory", code: "MC"))
		}
		let graphicsHeight = others.isEmpty ? body.height : body.height * 0.7
		if capacity.gpu > 0 {
			graphics(in: CGRect(x: body.minX, y: body.minY, width: body.width, height: graphicsHeight), of: &gpu)
		}
		if !others.isEmpty {
			// With only two, each gets a row to itself, so neither name is squeezed.
			blocks(others, in: CGRect(x: body.minX, y: body.minY + graphicsHeight + gutter, width: body.width, height: body.height - graphicsHeight - gutter), of: &gpu, isStacked: others.count == 2)
		}

		dies.append(cpu)
		dies.append(gpu)
		bridges.append(Bridge(frame: CGRect(x: x + first, y: y + height * 0.05, width: bridge, height: height * 0.9), title: dieLayout == "Four dies" ? "Fusion" : configuration.text("interconnect") ?? "", isVertical: true))
		return CGRect(x: x, y: y, width: width, height: height)
	}

	/// The second of two dies, turned to face the first.
	func mirrored(_ die: Die, in space: CGRect? = nil) -> Die {
		let space = space ?? die.frame
		func flip(_ rect: CGRect) -> CGRect {
			CGRect(x: rect.minX, y: space.maxY - (rect.maxY - space.minY), width: rect.width, height: rect.height)
		}
		var result = die
		result.frame = flip(die.frame)
		result.nameBox = die.nameBox.map(flip)
		for index in result.cells.indices { result.cells[index].frame = flip(result.cells[index].frame) }
		for index in result.labels.indices { result.labels[index].frame = flip(result.labels[index].frame) }
		return result
	}

	/// Each die's part of a count.
	func share(_ count: Int) -> Int {
		(count + shares - 1) / shares
	}
}

// MARK: - CPU and Neural Engine

private nonisolated extension ChipSchematic {
	/// The name, then the CPU cores from fastest down, then the Neural Engine.
	mutating func processors(in area: CGRect, of die: inout Die) {
		let groups = capacity.cpu.map { ChipConfiguration.CoreGroup(kind: $0.kind, count: share($0.count)) }
		let neural = share(capacity.neural)
		let hasDual = configuration.neuralEngines.count > 1 || capacity.neural > 16 * shares

		let nameHeight = min(max(area.height * 0.14, textSize * 2), area.width * 0.36)
		let neuralShare: CGFloat = neural == 0 ? 0 : neural > 16 ? 0.27 : neural > 8 ? 0.21 : 0.13
		let neuralHeight = area.height * neuralShare

		var top = area.minY
		die.nameBox = CGRect(x: area.minX, y: top, width: area.width, height: nameHeight)
		top += nameHeight + gutter
		let bottom = area.maxY - (neural > 0 ? neuralHeight + gutter : 0)

		let weights: [CGFloat] = groups.indices.map { index in
			if groups.count == 1 { return 1 }
			if index == 0 { return groups.count == 2 ? 1.75 : 1.4 }
			// A long run of second cores needs as much room as the first.
			return groups[index].count > 8 ? 1.5 : 1
		}
		let total = weights.reduce(0, +)
		let free = bottom - top - gutter * CGFloat(max(0, groups.count - 1))
		for (index, group) in groups.enumerated() {
			let height = free * weights[index] / max(total, 1)
			let frame = CGRect(x: area.minX, y: top, width: area.width, height: height)
			cores(group, index: index, of: groups.count, in: frame, die: &die)
			top += height + gutter
		}

		guard neural > 0 else { return }
		let frame = CGRect(x: area.minX, y: area.maxY - neuralHeight, width: area.width, height: neuralHeight)
		let present = share(configuration.neuralCores)
		let rows = neural > 16 ? 4 : neural > 8 ? 2 : 1
		for (index, cell) in Self.grid(frame, count: neural, rows: rows, gutter: gutter * 0.8).enumerated() {
			die.cells.append(Cell(frame: cell, pattern: .neural, isMissing: index >= present))
		}
		if present > 0 {
			let detail = hasDual && configuration.neuralEngines.count > 1 && shares == 1 ? "Dual \(configuration.neuralEngines[0])-core" : "\(present) cores"
			label(in: frame, of: &die, [["Neural Engine", detail], ["Neural Engine"], ["NE \(present)"], ["NE"]], code: ("NE", "Neural Engine"))
		}
	}

	mutating func cores(_ group: ChipConfiguration.CoreGroup, index: Int, of groups: Int, in frame: CGRect, die: inout Die) {
		let count = group.count
		guard count > 0 else { return }
		let pattern: Pattern
		let rows: Int
		if index == 0 {
			pattern = .tallCore
			rows = count <= 6 ? 1 : count <= 12 ? 2 : 3
		} else if count <= 3 {
			pattern = groups == 3 && index == 1 ? .mediumCore : .wideCore
			rows = 1
		} else {
			pattern = count > 8 ? .mediumCore : .wideCore
			rows = count <= 4 ? 2 : count <= 6 ? (frame.height > frame.width * 0.45 ? 3 : 2) : count <= 8 ? 2 : 3
		}
		let present = share(configuration.cpuGroups.first { $0.kind == group.kind }?.count ?? 0)
		for (offset, cell) in Self.grid(frame, count: count, rows: rows, gutter: gutter).enumerated() {
			die.cells.append(Cell(frame: cell, pattern: pattern, isMissing: offset >= present))
		}
		guard present > 0 else { return }
		let kind = group.kind.isEmpty ? "cores" : group.kind
		let short = switch group.kind {
			case "performance": "perf"
			case "efficiency": "eff"
			case "": "cores"
			default: group.kind
		}
		label(in: frame, of: &die, [
			["CPU", "\(present) \(kind)"],
			["CPU \(present) \(kind)"],
			["\(present) \(kind)"],
			["CPU", "\(present) \(short)"],
			["\(present) \(short)"],
			["CPU \(present)"],
		], code: ("CPU", "Central Processing Unit"))
	}
}

// MARK: - GPU and the other blocks

private nonisolated extension ChipSchematic {
	struct Block {
		let pattern: Pattern
		let name: String
		let short: String
		let code: String
	}

	/// Only what the data names, in a fixed order.
	func otherBlocks() -> [Block] {
		let named = configuration.blocks
		var blocks: [Block] = []
		if !configuration.list("mediaEngine").isEmpty {
			blocks.append(Block(pattern: .media, name: "Media Engine", short: "Media", code: "ME"))
		}
		let known = [
			("Display Engine", Block(pattern: .display, name: "Display Engine", short: "Display", code: "DE")),
			("Thunderbolt Controllers", Block(pattern: .thunderbolt, name: "Thunderbolt", short: "Thunderbolt", code: "TB")),
			("USB Controller", Block(pattern: .usb, name: "USB Controller", short: "USB", code: "USB")),
			("Image Signal Processor", Block(pattern: .imageSignal, name: "Image Signal", short: "ISP", code: "ISP")),
			("Storage Controller", Block(pattern: .storage, name: "Storage", short: "Storage", code: "SC")),
			("Motion Coprocessor", Block(pattern: .motion, name: "Motion", short: "Motion", code: "MC")),
			("Secure Enclave", Block(pattern: .enclave, name: "Secure Enclave", short: "Enclave", code: "SE")),
		]
		blocks += known.filter { named.contains($0.0) }.map(\.1)
		return blocks
	}

	mutating func graphics(in frame: CGRect, of die: inout Die) {
		let count = share(capacity.gpu)
		let present = share(configuration.gpuCores ?? 0)
		let rows = Self.rows(for: count, in: frame.size)
		for (index, cell) in Self.grid(frame, count: count, rows: rows, gutter: gutter).enumerated() {
			die.cells.append(Cell(frame: cell, pattern: .gpu, isMissing: index >= present, hasAccent: configuration.hasNeuralAccelerators))
		}
		guard present > 0 else { return }
		let noun = present == 1 ? "core" : "cores"
		label(in: frame, of: &die, [["GPU", "\(present) \(noun)"], ["GPU \(present) \(noun)"], ["GPU \(present)"], ["GPU"]], code: ("GPU", "Graphics Processing Unit"))
	}

	mutating func blocks(_ blocks: [Block], in frame: CGRect, of die: inout Die, isStacked: Bool = false) {
		// Two to a row, or one where the space is narrow, with the last filling its row.
		let columns = isStacked || blocks.count < 2 || (frame.width < textSize * 13 && frame.height > textSize * 2.2 * CGFloat(blocks.count)) ? 1 : 2
		let rows = (blocks.count + columns - 1) / columns
		let height = (frame.height - gutter * CGFloat(rows - 1)) / CGFloat(rows)
		for (index, block) in blocks.enumerated() {
			let row = index / columns
			let inRow = min(columns, blocks.count - row * columns)
			let width = (frame.width - gutter * CGFloat(inRow - 1)) / CGFloat(inRow)
			let cell = CGRect(
				x: frame.minX + CGFloat(index % columns) * (width + gutter),
				y: frame.minY + CGFloat(row) * (height + gutter),
				width: width, height: height
			)
			die.cells.append(Cell(frame: cell, pattern: block.pattern))
			let words = block.name.split(separator: " ").map(String.init)
			var candidates = [[block.name]]
			if words.count > 1 { candidates.append(words) }
			candidates += [[block.short], [block.code]]
			let full = block.name == "Image Signal" ? "Image Signal Processor" : block.name
			label(in: cell, of: &die, candidates, code: (block.code, full))
		}
	}

	/// Adds the first wording that fits, noting the code for the key if it comes to that.
	mutating func label(in frame: CGRect, of die: inout Die, _ candidates: [[String]], code: (String, String)) {
		let room = frame.insetBy(dx: 1, dy: 1)
		func extent(_ lines: [String], _ size: CGFloat) -> CGSize {
			let longest = lines.map(\.count).max() ?? 0
			return CGSize(width: CGFloat(longest) * size * Self.advance + 6, height: CGFloat(lines.count) * size * 1.25 + 3)
		}
		var size = textSize
		var lines = candidates.first { extent($0, size).width <= room.width && extent($0, size).height <= room.height }
		if lines == nil {
			size = min(textSize, 9)
			lines = candidates.first { extent($0, size).width <= room.width && extent($0, size).height <= room.height }
		}
		// Nothing fits, so the shortest is drawn anyway.
		let chosen = lines ?? candidates[candidates.count - 1]
		if chosen.count == 1, chosen[0] == code.0 || chosen[0].hasPrefix(code.0 + " "), chosen[0] != code.1, code.0 != code.1, code.0 != "CPU", code.0 != "GPU", code.0 != "USB", !codes.contains(where: { $0.code == code.0 }) {
			codes.append((code.0, code.1))
		}
		die.labels.append(Label(frame: frame, lines: chosen, size: size))
	}

	/// How many rows make GPU cells taller than they're wide, as Apple draws them.
	static func rows(for count: Int, in space: CGSize) -> Int {
		guard count > 3 else { return 1 }
		return (1 ... 8).min { first, second in
			func badness(_ rows: Int) -> Double {
				let columns = (count + rows - 1) / rows
				let aspect = Double(space.height / CGFloat(rows)) / Double(space.width / CGFloat(columns))
				let waste = Double(rows * columns - count) / Double(count)
				return abs(log(aspect / 2)) + waste
			}
			return badness(first) < badness(second)
		} ?? 1
	}

	/// Cells packed into every bit of the space, a row with one fewer having wider ones.
	static func grid(_ frame: CGRect, count: Int, rows: Int, gutter: CGFloat) -> [CGRect] {
		let rows = max(1, min(rows, count))
		let height = (frame.height - gutter * CGFloat(rows - 1)) / CGFloat(rows)
		var result: [CGRect] = []
		for row in 0 ..< rows {
			let inRow = count / rows + (row < count % rows ? 1 : 0)
			let width = (frame.width - gutter * CGFloat(inRow - 1)) / CGFloat(inRow)
			for column in 0 ..< inRow {
				result.append(CGRect(x: frame.minX + CGFloat(column) * (width + gutter), y: frame.minY + CGFloat(row) * (height + gutter), width: width, height: height))
			}
		}
		return result
	}
}

// MARK: - Memory and notes

private nonisolated extension ChipSchematic {
	/// Unified memory as one package under the die. It says nothing about how many there really are.
	mutating func addMemory(left: CGFloat, width: CGFloat, y: CGFloat) -> CGFloat {
		let most = configuration.number("maxMemory")
		let bandwidth = configuration.number("memoryBandwidth")
		let isM = ChipName(configuration.chip).family == "M"
		guard isM, most != nil || bandwidth != nil else { return y }
		let figures = [most.map { "up to \(Int($0)) GB" }, bandwidth.map { "\($0.formatted()) GB/s" }].compactMap(\.self)
		var lines = ["Unified Memory", figures.joined(separator: " · ")]
		let room = width * 0.9 - 12
		if CGFloat(lines[1].count) * textSize * Self.advance > room {
			lines = ["Unified Memory"] + figures
		}
		let gap = max(12, width * 0.04)
		let height = CGFloat(lines.count) * textSize * 1.35 + 12
		let frame = CGRect(x: left + width * 0.03, y: y + gap, width: width * 0.94, height: height)
		// On a pair of dies, the memory is wired to the one with the GPU.
		let die = dieLayout == "Two dies" ? dies[1].frame : CGRect(x: frame.minX, y: y, width: frame.width, height: 0)
		memory = Memory(frame: frame, wires: CGRect(x: die.minX + die.width * 0.06, y: y, width: die.width * 0.88, height: gap), lines: lines)
		return frame.maxY
	}

	mutating func addNotes(left: CGFloat, width: CGFloat, y: CGFloat) -> CGFloat {
		var texts: [(String, Bool)] = []
		if !isCompact {
			if configuration.hasNeuralAccelerators, capacity.gpu > 0 {
				texts.append(("Neural Accelerator in each GPU core", true))
			}
			if shares > 1 {
				let each = dieLayout == "Four dies" ? "Each pair of dies" : "Each die"
				texts.append(("\(each): \(counts(divided: shares)). Total: \(counts(divided: 1)).", false))
			}
			if dieLayout == "Two dies" || dieLayout == "Four dies" {
				let placed: Set = ["Display Engine", "Thunderbolt Controllers", "USB Controller", "Neural Accelerators"]
				let unplaced = configuration.blocks.filter { !placed.contains($0) }
				if !unplaced.isEmpty {
					texts.append(("Also on the chip, die not stated: \(unplaced.joined(separator: ", "))", false))
				}
			}
		}
		if !codes.isEmpty {
			texts.append((codes.map { "\($0.code) = \($0.name)" }.joined(separator: " · "), false))
		}
		if !isCompact {
			texts.append(("A schematic, not a photo of the die.", false))
		}
		guard !texts.isEmpty else { return y }
		var y = y + 12
		let line = noteSize * 1.35
		for (text, hasAccent) in texts {
			let room = width - (hasAccent ? noteSize * 1.2 : 0)
			let perLine = max(8, Int(room / (noteSize * Self.advance)))
			for (index, piece) in Self.wrap(text, to: perLine).enumerated() {
				let length = CGFloat(piece.count) * noteSize * Self.advance
				let x = left + (width - length - (hasAccent ? noteSize * 1.2 : 0)) / 2
				notes.append(Note(origin: CGPoint(x: x, y: y), text: piece, hasAccent: hasAccent && index == 0))
				y += line
			}
			y += 3
		}
		return y
	}

	/// Such as `12-core CPU, 38-core GPU, 16-core Neural Engine`.
	func counts(divided: Int) -> String {
		[
			configuration.cpuCores.map { "\($0 / divided)-core CPU" },
			configuration.gpuCores.map { "\($0 / divided)-core GPU" },
			configuration.neuralCores > 0 ? "\(configuration.neuralCores / divided)-core Neural Engine" : nil,
		].compactMap(\.self).joined(separator: ", ")
	}

	static func wrap(_ text: String, to length: Int) -> [String] {
		var lines: [String] = []
		var line = ""
		for word in text.split(separator: " ") {
			if line.isEmpty {
				line = String(word)
			} else if line.count + 1 + word.count <= length {
				line += " \(word)"
			} else {
				lines.append(line)
				line = String(word)
			}
		}
		if !line.isEmpty { lines.append(line) }
		return lines
	}
}
