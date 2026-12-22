import SwiftUI

/// A box for each version of a chip, with its schematic and figures. The version with the most cores comes
/// first and is drawn in full, and the others show which of its cores they lack.
struct ChipConfigurationsSection: View {
	@Environment(\.catalogue) private var catalogue
	let part: Part

	private var configurations: [ChipConfiguration] {
		ChipConfiguration.all(of: part)
	}

	/// Only chips have boxes, and only with something to tell apart or to draw.
	var hasItems: Bool {
		Part.Kind.chipKinds.contains(part.type)
			&& (part.variants?.isEmpty == false || configurations.contains(where: \.hasDiagram))
	}

	/// The specs the boxes show, so the rows below don't repeat them.
	var shownKeys: Set<String> {
		guard hasItems else { return [] }
		var keys = Set(ChipFigure.commonKeys)
		for variant in part.variants ?? [] {
			keys.formUnion(variant.specs.keys)
		}
		if configurations.contains(where: \.hasDiagram) {
			keys.formUnion(["chipBlocks", "dieLayout", "interconnect"])
		}
		return keys
	}

	var body: some View {
		if hasItems {
			let all = configurations
			let capacity = ChipCapacity(all)
			let biggest = Self.biggest(of: all)
			VStack(spacing: 14) {
				if let biggest {
					box(biggest, capacity: capacity)
				}
				// Two to a row where the window has room.
				LazyVGrid(columns: [GridItem(.adaptive(minimum: biggest == nil ? 220 : 270), spacing: 14, alignment: .top)], spacing: 14) {
					ForEach(all.filter { $0.id != biggest?.id }) { configuration in
						box(configuration, capacity: capacity, comparedWith: biggest)
					}
				}
			}
		}
	}

	/// The one to draw in full: the most CPU and GPU cores among those that can be drawn.
	static func biggest(of configurations: [ChipConfiguration]) -> ChipConfiguration? {
		func cores(_ configuration: ChipConfiguration) -> Int {
			(configuration.cpuCores ?? 0) + (configuration.gpuCores ?? 0) + configuration.neuralCores
		}
		return configurations.filter(\.hasDiagram).max { cores($0) < cores($1) }
	}

	private func box(_ configuration: ChipConfiguration, capacity: ChipCapacity, comparedWith biggest: ChipConfiguration? = nil) -> some View {
		var figures = ChipFigure.all(of: configuration, in: part, properties: catalogue.properties)
		var sources: [Source] = []
		if configuration.hasDiagram {
			// What the drawing already says isn't written out again.
			var drawn: Set = ["cpuCores", "cpuLayout", "gpuCores", "neuralEngine"]
			if biggest == nil, ChipSchematic.drawsMemory(configuration) {
				drawn.formUnion(["maxMemory", "memoryBandwidth"])
			}
			for figure in figures where drawn.contains(figure.id) {
				if let source = figure.source, !sources.contains(source) { sources.append(source) }
			}
			figures.removeAll { drawn.contains($0.id) }
		}
		if let biggest, configuration.hasDiagram {
			// The full version's box already gives what they share.
			let shared = ChipFigure.all(of: biggest, in: part, properties: catalogue.properties)
			figures.removeAll { figure in
				shared.contains { $0.id == figure.id && $0.value == figure.value }
			}
		}
		return ChipConfigurationBox(
			configuration: configuration,
			capacity: capacity,
			figures: figures,
			sources: sources,
			isCompact: biggest != nil
		)
	}
}

/// One figure in a box, such as `GPU` over `10 cores`.
struct ChipFigure: Identifiable {
	let id: String
	let label: String
	let value: String
	var detail: String?
	var source: Source?

	/// Shown in the first box whether or not they differ between versions.
	static let commonKeys = ["cpuCores", "cpuLayout", "gpuCores", "neuralEngine", "maxMemory", "memoryBandwidth"]

	static func all(of configuration: ChipConfiguration, in part: Part, properties: [Property]) -> [ChipFigure] {
		let variant = part.variants?.first { $0.id == configuration.id }
		func figure(_ key: String, _ label: String, detail: String? = nil, _ text: (Spec) -> String?) -> ChipFigure? {
			guard let spec = configuration.specs[key] else { return nil }
			let source = spec.evidence?.first.flatMap { part.sources[$0.source] }
			return ChipFigure(id: key, label: label, value: text(spec) ?? "Unknown", detail: detail, source: source)
		}
		func cores(_ spec: Spec) -> String? {
			spec.value.number.map { "\($0.formatted()) \($0 == 1 ? "core" : "cores")" }
		}
		var figures = [
			figure("cpuCores", "CPU", detail: configuration.text("cpuLayout"), cores),
			figure("gpuCores", "GPU", cores),
			figure("neuralEngine", "Neural Engine") { $0.value.string },
			figure("maxMemory", "Memory") { spec in spec.value.number.map { "Up to \($0.formatted()) GB" } },
			figure("memoryBandwidth", "Bandwidth") { spec in spec.value.number.map { "\($0.formatted()) GB/s" } },
		].compactMap(\.self)

		// Anything else this version doesn't share with the others.
		for property in properties where variant?.specs[property.key] != nil && !commonKeys.contains(property.key) {
			let extra = figure(property.key, property.label) { spec in
				if let number = spec.value.number {
					return [number.formatted(), property.unit].compactMap(\.self).joined(separator: " ")
				}
				if let bool = spec.value.bool {
					return bool ? "Yes" : "No"
				}
				let strings = spec.value.strings
				return strings.isEmpty ? nil : strings.joined(separator: ", ")
			}
			if let extra { figures.append(extra) }
		}
		return figures
	}
}

/// A version's name, its schematic if it has one, and its figures.
struct ChipConfigurationBox: View {
	@Environment(\.dynamicTypeSize) private var typeSize
	let configuration: ChipConfiguration
	let capacity: ChipCapacity
	let figures: [ChipFigure]
	/// Where the figures the drawing states came from.
	let sources: [Source]
	let isCompact: Bool

	var body: some View {
		DiagramPanel { _ in
			VStack(alignment: .leading, spacing: 14) {
				if let name = configuration.name {
					Text(name)
						.font(.headline)
						.frame(maxWidth: .infinity, alignment: .leading)
						.accessibilityAddTraits(.isHeader)
				}
				if configuration.hasDiagram {
					ChipDiagram(configuration: configuration, capacity: capacity, isCompact: isCompact)
						.contextMenu {
							ForEach(sources, id: \.url) { source in
								Link(destination: source.url) { Label(sources.count == 1 ? "Open Source" : source.title, systemImage: "safari") }
							}
						}
				}
				if !figures.isEmpty {
					LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 200 : 110), spacing: 10, alignment: .top)], alignment: .leading, spacing: 12) {
						ForEach(figures) { ChipFigureView(figure: $0) }
					}
				}
			}
			.padding(.horizontal, 4)
		}
	}
}

private struct ChipFigureView: View {
	let figure: ChipFigure

	var body: some View {
		VStack(alignment: .leading, spacing: 2) {
			Text(figure.label)
				.font(.caption)
				.foregroundStyle(.secondary)
			Text(figure.value)
				.font(.subheadline.weight(.semibold))
				.foregroundStyle(figure.value == "Unknown" ? .tertiary : .primary)
			if let detail = figure.detail {
				Text(detail)
					.font(.caption2)
					.foregroundStyle(.secondary)
			}
		}
		.fixedSize(horizontal: false, vertical: true)
		.frame(maxWidth: .infinity, alignment: .leading)
		.accessibilityElement(children: .combine)
		.contextMenu {
			if let source = figure.source {
				Link(destination: source.url) { Label("Open Source", systemImage: "safari") }
			}
		}
	}
}
