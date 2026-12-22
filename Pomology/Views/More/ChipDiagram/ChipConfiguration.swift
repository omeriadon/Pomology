import Foundation

/// One version of a chip as the diagram and figures see it: the part's specs with the version's over them.
nonisolated struct ChipConfiguration: Identifiable, Hashable, Sendable {
	struct CoreGroup: Hashable, Sendable {
		/// `super`, `performance` or `efficiency`, or empty when only the total is known.
		let kind: String
		let count: Int
	}

	let id: String
	/// The version's name, or nothing for a chip with only one.
	let name: String?
	let chip: String
	let specs: [String: Spec]

	static func all(of part: Part) -> [ChipConfiguration] {
		guard let variants = part.variants, !variants.isEmpty else {
			return [ChipConfiguration(id: part.id, name: nil, chip: part.name, specs: part.specs)]
		}
		return variants.map { variant in
			let specs = part.specs.merging(variant.specs) { _, new in new }
			return ChipConfiguration(id: variant.id, name: variant.name, chip: part.name, specs: specs)
		}
	}

	func number(_ key: String) -> Double? { specs[key]?.value.number }
	func text(_ key: String) -> String? { specs[key]?.value.string }
	func list(_ key: String) -> [String] { specs[key]?.value.strings ?? [] }

	var cpuCores: Int? { number("cpuCores").map(Int.init) }
	var gpuCores: Int? { number("gpuCores").map(Int.init) }

	/// Only A- and M-series chips are drawn, and only those with a GPU count or a CPU layout.
	var hasDiagram: Bool {
		let family = ChipName(chip).family
		return (family == "A" || family == "M") && (gpuCores != nil || text("cpuLayout") != nil)
	}

	/// Such as `2 super, 3 performance, 5 efficiency`, fastest first.
	var cpuGroups: [CoreGroup] {
		let groups = (text("cpuLayout") ?? "").split(separator: ",").compactMap { piece -> CoreGroup? in
			let words = piece.split(separator: " ")
			guard words.count == 2, let count = Int(words[0]) else { return nil }
			return CoreGroup(kind: String(words[1]), count: count)
		}
		if groups.isEmpty, let cpuCores {
			return [CoreGroup(kind: "", count: cpuCores)]
		}
		return groups
	}

	/// The cores in each Neural Engine: two entries for `Dual 16-core`.
	var neuralEngines: [Int] {
		guard let text = text("neuralEngine"), let count = Int(text.filter(\.isNumber)) else { return [] }
		return text.hasPrefix("Dual") ? [count, count] : [count]
	}

	var neuralCores: Int { neuralEngines.reduce(0, +) }

	var blocks: [String] { list("chipBlocks") }
	var hasNeuralAccelerators: Bool { blocks.contains("Neural Accelerators") }
}

/// The most cores of each kind across a chip's versions, so a smaller version can show what it lacks.
nonisolated struct ChipCapacity: Hashable, Sendable {
	var cpu: [ChipConfiguration.CoreGroup] = []
	var gpu = 0
	var neural = 0

	init(_ configurations: [ChipConfiguration]) {
		for configuration in configurations {
			for group in configuration.cpuGroups {
				if let index = cpu.firstIndex(where: { $0.kind == group.kind }) {
					cpu[index] = .init(kind: group.kind, count: max(cpu[index].count, group.count))
				} else {
					cpu.append(group)
				}
			}
			gpu = max(gpu, configuration.gpuCores ?? 0)
			neural = max(neural, configuration.neuralCores)
		}
		let order = ["super", "performance", "efficiency", ""]
		cpu.sort { (order.firstIndex(of: $0.kind) ?? 4) < (order.firstIndex(of: $1.kind) ?? 4) }
	}
}
