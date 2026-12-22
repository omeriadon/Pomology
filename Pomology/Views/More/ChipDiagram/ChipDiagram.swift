import SwiftUI

/// What's in one version of a chip, drawn as a schematic die in the chip's colours. It stays dark in light mode.
struct ChipDiagram: View {
	@ScaledMetric(relativeTo: .caption2) private var textScale = 1.0
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.dynamicTypeSize) private var typeSize
	let configuration: ChipConfiguration
	let capacity: ChipCapacity
	var isCompact = false

	var body: some View {
		// Lines and labels can't grow with the largest text sizes, so those get a plain list.
		let showsCallouts = !typeSize.isAccessibilitySize
		VStack(spacing: 14) {
			ChipSchematicLayout(configuration: configuration, capacity: capacity, textScale: textScale, isCompact: isCompact, showsCallouts: showsCallouts) {
				Canvas { context, size in
					let schematic = schematic(width: size.width, showsCallouts: showsCallouts)
					ChipDiagramDrawing(schematic: schematic, chip: ChipName(configuration.chip), isDark: colorScheme == .dark).draw(in: context, showsCallouts: showsCallouts)
				}
			}
			.accessibilityElement()
			.accessibilityLabel(spoken)
			.accessibilityAddTraits(.isImage)

			if !showsCallouts {
				VStack(alignment: .leading, spacing: 8) {
					ForEach(Array(schematic(width: 320, showsCallouts: false).callouts.enumerated()), id: \.offset) { _, callout in
						Text([callout.title, callout.detail].compactMap(\.self).joined(separator: ": "))
							.font(.caption)
					}
				}
				.frame(maxWidth: .infinity, alignment: .leading)
				// The drawing's own description already says these.
				.accessibilityHidden(true)
			}
		}
	}

	private func schematic(width: CGFloat, showsCallouts: Bool) -> ChipSchematic {
		ChipSchematic(configuration: configuration, capacity: capacity, width: width, textScale: textScale, isCompact: isCompact, showsCallouts: showsCallouts)
	}

	private var spoken: String {
		var sentences = ["Schematic of the \(configuration.chip)\(configuration.name.map { ", \($0) version" } ?? "")."]
		let groups = configuration.cpuGroups.map { $0.kind.isEmpty ? "\($0.count)" : "\($0.count) \($0.kind)" }
		if !groups.isEmpty {
			sentences.append("CPU: \(groups.formatted(.list(type: .and))) cores.")
		}
		if let gpu = configuration.gpuCores {
			sentences.append("GPU: \(gpu) \(gpu == 1 ? "core" : "cores")\(configuration.hasNeuralAccelerators ? ", each with a Neural Accelerator" : "").")
		}
		if let neural = configuration.text("neuralEngine") {
			sentences.append("Neural Engine: \(neural).")
		}
		var blocks = configuration.blocks.filter { $0 != "Neural Accelerators" }
		if !configuration.list("mediaEngine").isEmpty { blocks.insert("Media Engine", at: 0) }
		if !blocks.isEmpty {
			sentences.append("Also \(blocks.formatted(.list(type: .and))).")
		}
		if let layout = configuration.text("dieLayout") {
			sentences.append("\(layout)\(configuration.text("interconnect").map { " joined by \($0)" } ?? "").")
		}
		let memory = [
			configuration.number("maxMemory").map { "up to \(Int($0)) gigabytes" },
			configuration.number("memoryBandwidth").map { "\($0.formatted()) gigabytes per second" },
		].compactMap(\.self)
		if !memory.isEmpty {
			sentences.append("Unified memory: \(memory.joined(separator: ", ")).")
		}
		return sentences.joined(separator: " ")
	}
}

/// As wide as it's given, and as tall as the schematic comes out at that width.
private struct ChipSchematicLayout: Layout {
	let configuration: ChipConfiguration
	let capacity: ChipCapacity
	let textScale: CGFloat
	let isCompact: Bool
	let showsCallouts: Bool

	func sizeThatFits(proposal: ProposedViewSize, subviews _: Subviews, cache _: inout ()) -> CGSize {
		let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 320
		return ChipSchematic(configuration: configuration, capacity: capacity, width: width, textScale: textScale, isCompact: isCompact, showsCallouts: showsCallouts).size
	}

	func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
		for subview in subviews {
			subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
		}
	}
}
