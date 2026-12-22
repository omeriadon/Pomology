import CoreGraphics
import Foundation

/// Where everything goes in a chip diagram, worked out from the specs and a width. It's a drawing of what's
/// in the chip, not of where Apple put it. The die carries only the chip's name, and its blocks are labelled
/// beside it.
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
	}

	struct Bridge {
		let frame: CGRect
		let title: String
		/// Standing up, between two dies side by side.
		let isVertical: Bool
		/// Connectors between two whole chips, not a strip between two halves of one.
		var isJoin = false
	}

	/// What holds two joined chips, with the name of the pair of them.
	struct Package {
		let frame: CGRect
		let nameBox: CGRect
		/// Rings each half that's itself two dies, so it reads as one chip.
		let halves: [CGRect]
	}

	struct Memory {
		let frame: CGRect
		/// Where the wires from the die above start and end.
		let wires: CGRect
		let lines: [String]
	}

	/// A label beside the die with a line to the block it names.
	struct Callout {
		enum Side { case left, right, top }

		let title: String
		let detail: String?
		var side = Side.left
		var titleLines: [String] = []
		var detailLines: [String] = []
		var frame = CGRect.zero
		/// On the block, where the line starts.
		var anchor = CGPoint.zero
		/// Where the line crosses the edge of the dies, turns, and ends.
		var edge: CGFloat = 0
		var turn: CGFloat = 0
		var end = CGPoint.zero
		/// The links between dies stand out from the rest.
		var isEmphasised = false
	}

	struct Note {
		var origin: CGPoint
		let text: String
	}

	/// The width of a monospaced character, as a share of the font size.
	static let advance: CGFloat = 0.62

	private(set) var size = CGSize.zero
	private(set) var dies: [Die] = []
	private(set) var bridges: [Bridge] = []
	private(set) var package: Package?
	private(set) var memory: Memory?
	private(set) var callouts: [Callout] = []
	private(set) var notes: [Note] = []
	private(set) var titleSize: CGFloat = 10.5
	private(set) var detailSize: CGFloat = 9.5
	private(set) var noteSize: CGFloat = 10
	private(set) var frameWidth: CGFloat = 6
	private(set) var gutter: CGFloat = 2

	private let configuration: ChipConfiguration
	private let capacity: ChipCapacity
	private let isCompact: Bool
	/// One column of blocks, for where there's no room for labels on both sides.
	private var isStacked = false
	private var isTight = false
	private var targets: [Target] = []

	/// A block that can be called out, once for each die that has it.
	private struct Target {
		let key: String
		let title: String
		var detail: String?
		var die: Int
		var frame: CGRect
		var cells: [CGRect]
		var isBridge = false
		var isVerticalBridge = false
	}

	private var dieLayout: String? { configuration.text("dieLayout") }
	private var isPair: Bool { dieLayout == "Two dies" || dieLayout == "Four dies" }
	/// Two whole Max chips, joined.
	private var isJoined: Bool { dieLayout == "Two Max dies" || dieLayout == "Four dies" }

	/// How many dies share the CPU, GPU and Neural Engine cores.
	private var shares: Int {
		switch dieLayout {
			case "Two Max dies", "Four dies": 2
			default: 1
		}
	}

	init(configuration: ChipConfiguration, capacity: ChipCapacity, width: CGFloat, textScale: CGFloat, isCompact: Bool, showsCallouts: Bool = true) {
		self.configuration = configuration
		self.capacity = capacity
		self.isCompact = isCompact
		let width = max(width, 120)
		let isWide = width > 450
		let scale = min(textScale, 1.3) * (isWide ? 1.1 : 1)
		titleSize = 10.5 * scale
		detailSize = 9.5 * scale
		noteSize = 10 * min(textScale, 2.4)

		let limit: CGFloat = isCompact ? (isPair ? 320 : isJoined ? 246 : 230) : isPair ? 520 : isJoined ? 400 : capacity.gpu > 20 ? 470 : 420
		let gap: CGFloat = isWide ? 24 : 9

		// Which blocks are labelled doesn't depend on the size, so a first pass gives the widths of the labels.
		build(x: 0, y: 0, width: 300)
		var labels = showsCallouts ? makeCallouts(characters: isWide ? 16 : 11, assembly: CGRect(x: 0, y: 0, width: 300, height: 300)) : []
		var sides = columns(of: labels)
		func room() -> CGFloat {
			min(limit, width - sides.left - sides.right - gap * ((sides.left > 0 ? 1 : 0) + (sides.right > 0 ? 1 : 0)))
		}
		var span = room()

		// Where it's tight, the details wrap harder before anything else gives.
		if showsCallouts, span < 150, !isWide {
			isTight = true
			labels = makeCallouts(characters: 11, assembly: CGRect(x: 0, y: 0, width: 300, height: 300))
			sides = columns(of: labels)
			span = room()
		}

		// A pair of dies side by side needs far more room than one die does.
		if showsCallouts, !isCompact, span < (isPair ? 230 : 125) {
			isStacked = true
			build(x: 0, y: 0, width: 300)
			labels = makeCallouts(characters: isWide ? 16 : 11, assembly: CGRect(x: 0, y: 0, width: 300, height: 300))
			sides = columns(of: labels)
			span = min(limit, width - sides.right - gap)
		}
		span = max(span, 80)

		// Centred when both columns allow it, so it lines up with the memory and the notes.
		let leftRoom = sides.left > 0 ? sides.left + gap : 0
		let rightRoom = sides.right > 0 ? sides.right + gap : 0
		let x = max(leftRoom, min((width - span) / 2, width - rightRoom - span))
		let top: CGFloat = labels.contains { $0.side == .top } ? titleSize * 1.25 + detailSize * 1.25 + 12 : 0

		// Narrow dies are drawn taller, and every die is at least as tall as its labels need.
		let needed = [Callout.Side.left, .right].map { side in
			labels.filter { $0.side == side }.reduce(0) { $0 + height(of: $1) + 7 }
		}.max() ?? 0
		build(x: x, y: top, width: span, atLeast: needed)

		let assembly = package?.frame ?? dies.reduce(dies[0].frame) { $0.union($1.frame) }
		var bottom = assembly.maxY
		if !isCompact {
			bottom = addMemory(assembly: assembly, y: bottom)
		}
		if showsCallouts {
			callouts = makeCallouts(characters: isWide ? 16 : 11, assembly: assembly)
			place(assembly: assembly, gap: gap)
			bottom = max(bottom, callouts.map(\.frame.maxY).max() ?? 0)
		} else {
			// Read out under the die instead.
			callouts = makeCallouts(characters: 40, assembly: assembly)
		}
		if !isCompact {
			bottom = addNotes(width: width, y: bottom)
		}
		size = CGSize(width: width, height: ceil(bottom))
	}
}

// MARK: - Dies

private nonisolated extension ChipSchematic {
	/// Lays out the dies and the links between them, with room for labels `atLeast` tall.
	mutating func build(x: CGFloat, y: CGFloat, width: CGFloat, atLeast: CGFloat = 0) {
		dies = []
		bridges = []
		package = nil
		targets = []
		frameWidth = max(3.5, width * (dieLayout == nil ? 0.022 : 0.016))
		gutter = max(1.5, width * 0.006)

		if isJoined {
			joined(x: x, y: y, width: width, atLeast: atLeast)
		} else if dieLayout == "Two dies" {
			_ = pair(x: x, y: y, width: width, atLeast: atLeast, isMirrored: false)
		} else {
			_ = die(Section.all, x: x, y: y, width: width, height: isStacked ? nil : max(width * ratio(for: width), atLeast))
		}
	}

	/// How tall a single die is for its width.
	func ratio(for width: CGFloat) -> CGFloat {
		isCompact ? (capacity.gpu > 0 ? 1 : 0.8) : width < 260 ? 1.3 : 1
	}

	/// Two Max chips, each drawn as it is on its own page, with the second turned to face the first.
	mutating func joined(x: CGFloat, y: CGFloat, width: CGFloat, atLeast: CGFloat) {
		let pad = max(7, width * 0.03)
		let header = titleSize * 1.3 + 12
		let link = max(isCompact ? 20 : 30, width * 0.1)
		var inner = CGRect(x: x + pad, y: y + header, width: width - pad * 2, height: 0)
		var halves: [CGRect] = []
		if dieLayout == "Four dies" {
			// Each half is a CPU die and a GPU die, ringed as one chip.
			let ring = max(4, width * 0.015)
			inner = inner.insetBy(dx: ring, dy: 0)
			let room = (atLeast - link) / 2
			let first = pair(x: inner.minX, y: inner.minY + ring, width: inner.width, atLeast: room, isMirrored: false)
			halves.append(first.insetBy(dx: -ring, dy: -ring))
			join(x: inner.minX, y: halves[0].maxY, width: inner.width, height: link)
			let second = pair(x: inner.minX, y: halves[0].maxY + link + ring, width: inner.width, atLeast: room, isMirrored: true)
			halves.append(second.insetBy(dx: -ring, dy: -ring))
		} else {
			let height = isStacked ? nil : max(inner.width * ratio(for: inner.width), (atLeast - link) / 2)
			let first = die(Section.all, x: inner.minX, y: inner.minY, width: inner.width, height: height)
			join(x: inner.minX, y: first.maxY, width: inner.width, height: link)
			mirroredDie(Section.all, x: inner.minX, y: first.maxY + link, width: inner.width, height: isStacked ? nil : first.height)
		}
		let bottom = halves.last?.maxY ?? dies[dies.count - 1].frame.maxY
		package = Package(
			frame: CGRect(x: x, y: y, width: width, height: bottom + pad - y),
			nameBox: CGRect(x: x + pad, y: y, width: width - pad * 2, height: header),
			halves: halves
		)
	}

	mutating func join(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) {
		let frame = CGRect(x: x + width * 0.03, y: y, width: width * 0.94, height: height)
		bridges.append(Bridge(frame: frame, title: configuration.text("interconnect") ?? "", isVertical: false, isJoin: true))
		if let title = configuration.text("interconnect") {
			targets.append(Target(key: "bridge", title: title, die: dies.count, frame: frame, cells: [frame], isBridge: true))
		}
	}

	/// A CPU die and a GPU die joined: side by side, or one above the other where it's narrow. Returns the space they take.
	mutating func pair(x: CGFloat, y: CGFloat, width: CGFloat, atLeast: CGFloat, isMirrored: Bool) -> CGRect {
		let link = max(isCompact ? 14 : 20, width * 0.055)
		let title = "Fusion Architecture"
		if isStacked {
			// The second pair is turned over, so its GPU die faces the first.
			let order: [[Section]] = isMirrored ? [Section.graphicsDie, Section.processorDie] : [Section.processorDie, Section.graphicsDie]
			let first = die(order[0], x: x, y: y, width: width, height: nil)
			horizontalBridge(x: x, y: first.maxY, width: width, height: link, title: dieLayout == "Four dies" ? title : configuration.text("interconnect"), key: "fusion")
			let second = die(order[1], x: x, y: first.maxY + link, width: width, height: nil)
			return first.union(second)
		}
		let height = max(width * (width < 260 ? 1 : 0.8), atLeast)
		let first = (width - link) * 0.44
		let left = CGRect(x: x, y: y, width: first, height: height)
		let right = CGRect(x: x + first + link, y: y, width: width - first - link, height: height)
		for (sections, frame) in [(Section.processorDie, left), (Section.graphicsDie, right)] {
			if isMirrored {
				mirroredDie(sections, x: frame.minX, y: y, width: frame.width, height: height)
			} else {
				_ = die(sections, x: frame.minX, y: y, width: frame.width, height: height)
			}
		}
		let bridge = CGRect(x: x + first, y: y + height * 0.05, width: link, height: height * 0.9)
		bridges.append(Bridge(frame: bridge, title: title, isVertical: true))
		// Named once, from the first pair.
		if !isMirrored {
			targets.append(Target(key: "fusion", title: dieLayout == "Four dies" ? title : configuration.text("interconnect") ?? title, detail: dieLayout == "Four dies" ? "in each pair" : nil, die: dies.count - 1, frame: bridge, cells: [bridge], isBridge: true, isVerticalBridge: true))
		}
		return CGRect(x: x, y: y, width: width, height: height)
	}

	mutating func horizontalBridge(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, title: String?, key: String = "bridge") {
		let frame = CGRect(x: x + width * 0.04, y: y, width: width * 0.92, height: height)
		bridges.append(Bridge(frame: frame, title: title ?? "", isVertical: false))
		if let title, !targets.contains(where: { $0.key == key }) {
			let detail = key == "fusion" && dieLayout == "Four dies" ? "in each pair" : nil
			targets.append(Target(key: key, title: title, detail: detail, die: dies.count, frame: frame, cells: [frame], isBridge: true))
		}
	}
}

// MARK: - One die

private nonisolated extension ChipSchematic {
	enum Section {
		case name, processors, neural, connections, graphics, blocks, graphicsBlocks

		static let all: [Section] = [.name, .processors, .neural, .graphics, .blocks]
		static let processorDie: [Section] = [.name, .processors, .neural, .connections]
		static let graphicsDie: [Section] = [.graphics, .graphicsBlocks]
	}

	/// A die turned over to face the one before it.
	mutating func mirroredDie(_ sections: [Section], x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat?) {
		let count = targets.count
		let frame = die(sections, x: x, y: y, width: width, height: height)
		func flip(_ rect: CGRect) -> CGRect {
			CGRect(x: rect.minX, y: frame.maxY - (rect.maxY - frame.minY), width: rect.width, height: rect.height)
		}
		let index = dies.count - 1
		dies[index].nameBox = dies[index].nameBox.map(flip)
		for cell in dies[index].cells.indices { dies[index].cells[cell].frame = flip(dies[index].cells[cell].frame) }
		for target in count ..< targets.count {
			targets[target].frame = flip(targets[target].frame)
			targets[target].cells = targets[target].cells.map(flip)
		}
	}

	/// Lays out a die, as tall as given, or as tall as its sections come to in one column.
	mutating func die(_ sections: [Section], x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat?) -> CGRect {
		dies.append(Die(frame: CGRect(x: x, y: y, width: width, height: height ?? 0)))
		let others = blockList(for: sections)
		if height != nil {
			columns(sections, others, in: dies[dies.count - 1].frame.insetBy(dx: frameWidth, dy: frameWidth))
		} else {
			let total = column(sections, others, x: x + frameWidth, y: y + frameWidth, width: width - frameWidth * 2)
			dies[dies.count - 1].frame.size.height = total + frameWidth * 2
		}
		return dies[dies.count - 1].frame
	}

	/// The name, CPU and Neural Engine on the left, the GPU and everything else on the right.
	mutating func columns(_ sections: [Section], _ others: [Block], in inside: CGRect) {
		let gpu = sections.contains(.graphics) ? share(capacity.gpu) : 0
		let hasLeft = sections.contains(.processors)
		let hasRight = gpu > 0 || (!others.isEmpty && !sections.contains(.connections))
		let leftShare: CGFloat = !hasRight ? 1 : !hasLeft ? 0 : gpu > 30 ? 0.37 : gpu > 20 ? 0.42 : gpu > 12 ? 0.45 : 0.5
		let leftWidth = leftShare == 1 ? inside.width : leftShare == 0 ? 0 : (inside.width - gutter) * leftShare
		if hasLeft {
			var area = CGRect(x: inside.minX, y: inside.minY, width: leftWidth, height: inside.height)
			// A CPU die has its connections across the bottom.
			if sections.contains(.connections), !others.isEmpty {
				let extra = inside.height * 0.13
				area.size.height -= extra + gutter
				stack(others, in: CGRect(x: area.minX, y: area.maxY + gutter, width: area.width, height: extra))
			}
			processors(in: area)
		}
		guard hasRight else { return }
		let x = leftWidth > 0 ? inside.minX + leftWidth + gutter : inside.minX
		let right = CGRect(x: x, y: inside.minY, width: inside.maxX - x, height: inside.height)
		let list = sections.contains(.connections) ? [] : others
		var gpuHeight: CGFloat = 0
		if gpu > 0 {
			let most: CGFloat = list.count > 3 ? 0.5 : gpu > 30 ? 0.68 : gpu > 20 ? 0.62 : gpu > 12 ? 0.58 : 0.54
			gpuHeight = list.isEmpty ? right.height : right.height * most
			graphics(in: CGRect(x: right.minX, y: right.minY, width: right.width, height: gpuHeight))
		}
		if !list.isEmpty {
			let top = gpu > 0 ? right.minY + gpuHeight + gutter : right.minY
			stack(list, in: CGRect(x: right.minX, y: top, width: right.width, height: right.maxY - top))
		}
	}

	/// Every section in one column. Returns how tall it came to.
	mutating func column(_ sections: [Section], _ others: [Block], x: CGFloat, y: CGFloat, width: CGFloat) -> CGFloat {
		var top = y
		func take(_ height: CGFloat) -> CGRect {
			defer { top += height + gutter }
			return CGRect(x: x, y: top, width: width, height: height)
		}
		if sections.contains(.name) {
			dies[dies.count - 1].nameBox = take(width * 0.18)
		}
		if sections.contains(.processors) {
			for (index, group) in shared(capacity.cpu).enumerated() {
				cores(group, index: index, of: capacity.cpu.count, in: take(width * (index == 0 ? 0.42 : group.count > 8 ? 0.34 : 0.26)))
			}
		}
		if sections.contains(.neural), capacity.neural > 0 {
			let count = share(capacity.neural)
			neuralEngine(in: take(width * (count > 16 ? 0.34 : count > 8 ? 0.2 : 0.12)))
		}
		if sections.contains(.graphics), capacity.gpu > 0 {
			let count = share(capacity.gpu)
			graphics(in: take(width * (count > 30 ? 0.75 : count > 12 ? 0.6 : 0.45)))
		}
		if !others.isEmpty {
			let each = max(width * 0.14, titleSize * 2)
			stack(others, in: take(each * CGFloat(others.count) + gutter * CGFloat(others.count - 1)))
		}
		return top - gutter - y
	}

	/// Each die's part of a count.
	func share(_ count: Int) -> Int {
		(count + shares - 1) / shares
	}

	func shared(_ groups: [ChipConfiguration.CoreGroup]) -> [ChipConfiguration.CoreGroup] {
		groups.map { ChipConfiguration.CoreGroup(kind: $0.kind, count: share($0.count)) }
	}

	/// Such as `8 cores`, or `2 × 8 cores` for each of two identical dies.
	func counted(_ count: Int, _ noun: String) -> String {
		shares > 1 ? "\(shares) × \(count) \(noun)" : "\(count) \(noun)"
	}
}

// MARK: - CPU and Neural Engine

private nonisolated extension ChipSchematic {
	/// The name, then the CPU cores from fastest down, then the Neural Engine.
	mutating func processors(in area: CGRect) {
		let groups = shared(capacity.cpu)
		let neural = share(capacity.neural)

		let nameHeight = min(max(area.height * 0.14, 18), area.width * 0.4)
		let neuralShare: CGFloat = neural == 0 ? 0 : neural > 16 ? 0.27 : neural > 8 ? 0.2 : 0.13
		let neuralHeight = area.height * neuralShare

		var top = area.minY
		dies[dies.count - 1].nameBox = CGRect(x: area.minX, y: top, width: area.width, height: nameHeight)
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
			cores(group, index: index, of: groups.count, in: CGRect(x: area.minX, y: top, width: area.width, height: height))
			top += height + gutter
		}

		if neural > 0 {
			neuralEngine(in: CGRect(x: area.minX, y: area.maxY - neuralHeight, width: area.width, height: neuralHeight))
		}
	}

	mutating func neuralEngine(in frame: CGRect) {
		let neural = share(capacity.neural)
		let present = share(configuration.neuralCores)
		let rows = neural > 16 ? 4 : neural > 8 ? 2 : 1
		let cells = Self.grid(frame, count: neural, rows: rows, gutter: gutter * 0.8)
		for (index, cell) in cells.enumerated() {
			dies[dies.count - 1].cells.append(Cell(frame: cell, pattern: .neural, isMissing: index >= present))
		}
		// A smaller version's box only labels what sets it apart.
		guard present > 0, !isCompact || configuration.neuralCores != capacity.neural else { return }
		let engines = configuration.neuralEngines
		let detail = engines.count > 1 && shares == 1 ? "Dual \(engines[0])-core" : counted(present, "cores")
		targets.append(Target(key: "neural", title: "Neural Engine", detail: detail, die: dies.count - 1, frame: frame, cells: cells))
	}

	mutating func cores(_ group: ChipConfiguration.CoreGroup, index: Int, of groups: Int, in frame: CGRect) {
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
			rows = count <= 4 ? (frame.width > frame.height * 3 ? 1 : 2) : count <= 6 ? (frame.height > frame.width * 0.45 ? 3 : 2) : count <= 8 ? 2 : 3
		}
		let present = share(configuration.cpuGroups.first { $0.kind == group.kind }?.count ?? 0)
		let cells = Self.grid(frame, count: count, rows: rows, gutter: gutter)
		for (offset, cell) in cells.enumerated() {
			dies[dies.count - 1].cells.append(Cell(frame: cell, pattern: pattern, isMissing: offset >= present))
		}
		guard present > 0 else { return }
		let detail = counted(present, group.kind.isEmpty ? (present == 1 ? "core" : "cores") : group.kind)
		targets.append(Target(key: "cpu-\(group.kind)", title: "CPU", detail: detail, die: dies.count - 1, frame: frame, cells: cells))
	}
}

// MARK: - GPU and the other blocks

private nonisolated extension ChipSchematic {
	struct Block {
		let pattern: Pattern
		let name: String
	}

	/// The blocks that aren't cores a die holds. Only what the data names, in a fixed order.
	func blockList(for sections: [Section]) -> [Block] {
		let named = configuration.blocks
		var blocks: [Block] = []
		if !configuration.list("mediaEngine").isEmpty {
			blocks.append(Block(pattern: .media, name: "Media Engine"))
		}
		let known: [(String, Pattern, String)] = [
			("Display Engine", .display, "Display Engine"),
			("Thunderbolt Controllers", .thunderbolt, "Thunderbolt"),
			("USB Controller", .usb, "USB Controller"),
			("Image Signal Processor", .imageSignal, "Image Signal Processor"),
			("Storage Controller", .storage, "Storage Controller"),
			("Motion Coprocessor", .motion, "Motion Coprocessor"),
			("Secure Enclave", .enclave, "Secure Enclave"),
		]
		blocks += known.filter { named.contains($0.0) }.map { Block(pattern: $0.1, name: $0.2) }

		if sections.contains(.connections) {
			return blocks.filter { $0.pattern == .thunderbolt || $0.pattern == .usb }
		}
		if sections.contains(.graphicsBlocks) {
			var list = blocks.filter { $0.pattern == .media || $0.pattern == .display }
			if configuration.number("memoryBandwidth") != nil || configuration.number("maxMemory") != nil {
				list.append(Block(pattern: .memoryController, name: "Memory Controllers"))
			}
			return list
		}
		return sections.contains(.blocks) ? blocks : []
	}

	mutating func graphics(in frame: CGRect) {
		let count = share(capacity.gpu)
		let present = share(configuration.gpuCores ?? 0)
		let rows = Self.rows(for: count, in: frame.size)
		let cells = Self.grid(frame, count: count, rows: rows, gutter: gutter)
		for (index, cell) in cells.enumerated() {
			dies[dies.count - 1].cells.append(Cell(frame: cell, pattern: .gpu, isMissing: index >= present, hasAccent: configuration.hasNeuralAccelerators))
		}
		guard present > 0 else { return }
		targets.append(Target(key: "gpu", title: "GPU", detail: counted(present, present == 1 ? "core" : "cores"), die: dies.count - 1, frame: frame, cells: cells))
		guard !isCompact, configuration.hasNeuralAccelerators else { return }
		// Points at the accent in one core of the bottom row, on whichever side its label goes.
		let accents = cells.prefix(present).map(Self.accent)
		let lowest = accents.map(\.midY).max() ?? 0
		targets.append(Target(key: "accelerator", title: "Neural Accelerator", detail: "in each GPU core", die: dies.count - 1, frame: frame, cells: accents.filter { $0.midY > lowest - 1 }))
	}

	/// One block to a row, so each reaches the edge its label is on.
	mutating func stack(_ blocks: [Block], in frame: CGRect) {
		let height = (frame.height - gutter * CGFloat(blocks.count - 1)) / CGFloat(blocks.count)
		for (index, block) in blocks.enumerated() {
			let cell = CGRect(x: frame.minX, y: frame.minY + CGFloat(index) * (height + gutter), width: frame.width, height: height)
			dies[dies.count - 1].cells.append(Cell(frame: cell, pattern: block.pattern))
			if !isCompact {
				targets.append(Target(key: block.name, title: block.name, die: dies.count - 1, frame: cell, cells: [cell]))
			}
		}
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

// MARK: - Callouts

private nonisolated extension ChipSchematic {
	/// One label for each kind of block. Where dies are identical, the labels are shared out between them.
	func makeCallouts(characters: Int, assembly: CGRect) -> [Callout] {
		var keys: [String] = []
		// A smaller version's box only labels what sets it apart, which is never a link between dies.
		for target in targets where !keys.contains(target.key) && !(isCompact && target.isBridge) {
			keys.append(target.key)
		}
		return keys.map { key in
			let choices = targets.filter { $0.key == key }
			// The cores are named on the first die and the rest on the second.
			let prefersLast = key == "neural" || key == "Display Engine" || key == "Thunderbolt" || key == "Secure Enclave" || key == "Memory Controllers"
			let target = prefersLast ? choices[choices.count - 1] : choices[0]
			var callout = Callout(title: target.title, detail: target.detail)
			callout.titleLines = Self.wrap(target.title, to: characters)
			// The smaller text fits a little more in the same column.
			callout.detailLines = target.detail.map { Self.wrap($0, to: isTight ? characters : characters + 2) } ?? []
			callout.side = target.isVerticalBridge ? .top
				: isStacked || (target.isBridge && !target.isVerticalBridge) || target.frame.midX > assembly.midX + 1 ? .right : .left
			if callout.side == .top {
				callout.titleLines = [target.title]
				callout.detailLines = target.detail.map { [$0] } ?? []
			}
			callout.isEmphasised = target.isBridge
			// Which block, for placing it.
			callout.frame = target.frame
			callout.anchor = CGPoint(x: CGFloat(targets.firstIndex { $0.key == key && $0.die == target.die } ?? 0), y: target.frame.midY)
			return callout
		}
	}

	func width(of callout: Callout) -> CGFloat {
		let title = CGFloat(callout.titleLines.map(\.count).max() ?? 0) * titleSize
		let detail = CGFloat(callout.detailLines.map(\.count).max() ?? 0) * detailSize
		return ceil(max(title, detail) * Self.advance) + 1
	}

	func height(of callout: Callout) -> CGFloat {
		CGFloat(callout.titleLines.count) * titleSize * 1.25 + CGFloat(callout.detailLines.count) * detailSize * 1.25
	}

	/// The width of the labels on each side.
	func columns(of labels: [Callout]) -> (left: CGFloat, right: CGFloat) {
		(
			labels.filter { $0.side == .left }.map(width).max() ?? 0,
			labels.filter { $0.side == .right }.map(width).max() ?? 0
		)
	}

	/// Puts each label level with its block where it can, keeping their order so no lines cross.
	mutating func place(assembly: CGRect, gap: CGFloat) {
		for side in [Callout.Side.left, .right] {
			let order = callouts.indices.filter { callouts[$0].side == side }
				.sorted { callouts[$0].anchor.y < callouts[$1].anchor.y }
			let wanted = order.map { (index: $0, y: callouts[$0].anchor.y, height: height(of: callouts[$0])) }
			for (index, middle) in Self.spread(wanted, from: assembly.minY, to: assembly.maxY) {
				let target = targets[Int(callouts[index].anchor.x)]
				let isLeft = side == .left
				let edge = isLeft ? assembly.minX : assembly.maxX
				let inner = isLeft ? edge - gap : edge + gap
				let size = CGSize(width: width(of: callouts[index]), height: height(of: callouts[index]))
				callouts[index].frame = CGRect(x: isLeft ? inner - size.width : inner, y: middle - size.height / 2, width: size.width, height: size.height)

				// The line starts in whichever of the block's cells lies nearest the edge and the label.
				let outermost = isLeft ? target.cells.map(\.minX).min() ?? 0 : target.cells.map(\.maxX).max() ?? 0
				let atEdge = target.cells.filter { abs((isLeft ? $0.minX : $0.maxX) - outermost) < 1 }
				func nearest(_ cell: CGRect) -> CGFloat {
					let inset = min(cell.height * 0.3, 5)
					return min(max(middle, cell.minY + inset), cell.maxY - inset)
				}
				let cell = atEdge.min { abs(nearest($0) - middle) < abs(nearest($1) - middle) } ?? target.frame
				let into = min(cell.width * 0.5, 7)
				callouts[index].anchor = CGPoint(x: isLeft ? cell.minX + into : cell.maxX - into, y: nearest(cell))
				callouts[index].edge = edge
				callouts[index].turn = isLeft ? edge - 3 : edge + 3
				var end = CGPoint(x: isLeft ? inner + 3 : inner - 3, y: middle)
				if abs(end.y - callouts[index].anchor.y) < 1.5 { end.y = callouts[index].anchor.y }
				callouts[index].end = end
			}
		}
		for index in callouts.indices where callouts[index].side == .top {
			let target = targets[Int(callouts[index].anchor.x)]
			let size = CGSize(width: width(of: callouts[index]), height: height(of: callouts[index]))
			let x = target.frame.midX
			callouts[index].frame = CGRect(x: x - size.width / 2, y: assembly.minY - 12 - size.height, width: size.width, height: size.height)
			callouts[index].anchor = CGPoint(x: x, y: target.frame.minY + 6)
			callouts[index].edge = assembly.minY
			callouts[index].end = CGPoint(x: x, y: assembly.minY - 9)
		}
	}

	/// Moves labels apart just enough not to touch, within the die's height where they fit.
	static func spread(_ wanted: [(index: Int, y: CGFloat, height: CGFloat)], from: CGFloat, to: CGFloat) -> [(Int, CGFloat)] {
		let spacing: CGFloat = 7
		var tops = wanted.map { $0.y - $0.height / 2 }
		var lowest = from
		for (index, item) in wanted.enumerated() {
			tops[index] = max(tops[index], lowest)
			lowest = tops[index] + item.height + spacing
		}
		var highest = to
		for (index, item) in wanted.enumerated().reversed() {
			tops[index] = max(from, min(tops[index], highest - item.height))
			highest = tops[index] - spacing
		}
		lowest = from
		for (index, item) in wanted.enumerated() {
			tops[index] = max(tops[index], lowest)
			lowest = tops[index] + item.height + spacing
		}
		return wanted.indices.map { (wanted[$0].index, tops[$0] + wanted[$0].height / 2) }
	}
}

// MARK: - Memory and notes

private nonisolated extension ChipSchematic {
	/// Unified memory as one package under the die. It says nothing about how many there really are.
	mutating func addMemory(assembly: CGRect, y: CGFloat) -> CGFloat {
		let most = configuration.number("maxMemory")
		let bandwidth = configuration.number("memoryBandwidth")
		guard Self.drawsMemory(configuration) else { return y }
		let figures = [most.map { "up to \(Int($0)) GB" }, bandwidth.map { "\($0.formatted()) GB/s" }].compactMap(\.self)
		let room = assembly.width - 12
		func fits(_ text: String) -> Bool { CGFloat(text.count) * detailSize * Self.advance <= room }
		let joined = figures.joined(separator: " · ")
		var lines = ["Unified Memory"] + (fits(joined) ? [joined] : figures)
		if !fits(lines[0]) { lines.replaceSubrange(0 ... 0, with: ["Unified", "Memory"]) }
		let gap = max(10, assembly.width * 0.04)
		let height = CGFloat(lines.count) * detailSize * 1.35 + 12
		let frame = CGRect(x: assembly.minX, y: y + gap, width: assembly.width, height: height)
		// On a pair of dies, the memory is wired to the one with the GPU.
		let die = dieLayout == "Two dies" && !isStacked ? dies[1].frame : CGRect(x: frame.minX, y: y, width: frame.width, height: 0)
		memory = Memory(frame: frame, wires: CGRect(x: die.minX + die.width * 0.06, y: y, width: die.width * 0.88, height: gap), lines: lines)
		return frame.maxY
	}

	mutating func addNotes(width: CGFloat, y: CGFloat) -> CGFloat {
		var texts: [String] = []
		if isPair {
			let placed: Set = ["Display Engine", "Thunderbolt Controllers", "USB Controller", "Neural Accelerators"]
			let unplaced = configuration.blocks.filter { !placed.contains($0) }
			if !unplaced.isEmpty {
				texts.append("Also on the chip, die not stated: \(unplaced.joined(separator: ", "))")
			}
		}
		texts.append("A schematic, not a photo of the die.")
		var y = y + 12
		let line = noteSize * 1.35
		for text in texts {
			let perLine = max(8, Int(width / (noteSize * Self.advance)))
			for piece in Self.wrap(text, to: perLine) {
				let length = CGFloat(piece.count) * noteSize * Self.advance
				notes.append(Note(origin: CGPoint(x: (width - length) / 2, y: y), text: piece))
				y += line
			}
			y += 3
		}
		return y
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

nonisolated extension ChipSchematic {
	/// Only M-series chips are drawn with their memory, so other chips keep those figures in the text.
	static func drawsMemory(_ configuration: ChipConfiguration) -> Bool {
		ChipName(configuration.chip).family == "M" && (configuration.number("maxMemory") != nil || configuration.number("memoryBandwidth") != nil)
	}

	/// Where the Neural Accelerator sits in a GPU core.
	static func accent(in cell: CGRect) -> CGRect {
		let side = max(2.5, min(cell.width * 0.3, cell.height * 0.14))
		return CGRect(x: cell.midX - side / 2, y: cell.minY + cell.height * 0.74 - side / 2, width: side, height: side)
	}
}
