import SwiftUI

/// Memory and storage in one row, for devices where the storage size decides how much memory there is.
/// Each memory size has a line with the storage sizes it's sold with.
struct MemoryStorageRow: View {
	@Environment(\.catalogue) private var catalogue
	let row: SpecRow
	let groups: [MemoryByStorage]
	/// The configure-to-order rows beside this one, whose sizes are outlined. Macs only.
	var toOrder: [SpecRow] = []

	/// The rows this one stands in for.
	static let absorbedKeys: Set = ["storage", "memoryToOrder", "storageOptions", "storageToOrder"]

	private var formatter: SpecFormatter { SpecFormatter(units: .metric, catalogue: catalogue) }

	private func sizesToOrder(_ key: String) -> Set<Double> {
		Set(toOrder.first { $0.property.key == key }?.value.numbers ?? [])
	}

	var body: some View {
		let memoryToOrder = sizesToOrder("memoryToOrder")
		let storageToOrder = sizesToOrder("storageToOrder")
		VStack(alignment: .leading, spacing: 10) {
			Text("Memory and Storage").foregroundStyle(.secondary)
			VStack(spacing: 0) {
				ForEach(groups, id: \.self) { group in
					line(group, memoryToOrder: memoryToOrder, storageToOrder: storageToOrder)
					if group != groups.last { Divider() }
				}
			}
			.padding(.horizontal, 14)
			.background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 14))
			if !memoryToOrder.isEmpty || !storageToOrder.isEmpty {
				Text("Outlined sizes are configure-to-order.")
					.font(.caption)
					.foregroundStyle(.secondary)
			}
		}
		.padding(.vertical, 9)
		.contextMenu {
			if let source = row.source {
				Link(destination: source.url) { Label("Open Source", systemImage: "safari") }
			}
		}
	}

	private func line(_ group: MemoryByStorage, memoryToOrder: Set<Double>, storageToOrder: Set<Double>) -> some View {
		HStack(spacing: 16) {
			VStack(alignment: .leading, spacing: 4) {
				WrappingRow(isTrailing: false) {
					ForEach(group.memory, id: \.self) { size in
						SizeCapsule(text: memorySize(size), isToOrder: memoryToOrder.contains(size), isProminent: true)
					}
				}
				if let version = versionName(group.variant) {
					// A line each for CPU and GPU, so "10-core" never splits.
					Text(verbatim: version.replacing(", ", with: "\n")).font(.caption.monospaced()).foregroundStyle(.secondary)
				}
			}
			.frame(maxWidth: .infinity, alignment: .leading)
			Image(systemName: "arrow.right")
				.imageScale(.small)
				.foregroundStyle(.tertiary)
			WrappingRow(isTrailing: true) {
				ForEach(group.storage, id: \.self) { size in
					SizeCapsule(text: formatter.storageSize(size), isToOrder: storageToOrder.contains(size))
				}
			}
			.frame(maxWidth: .infinity, alignment: .trailing)
		}
		.padding(.vertical, 12)
		.accessibilityElement(children: .ignore)
		.accessibilityLabel(spoken(group, memoryToOrder: memoryToOrder, storageToOrder: storageToOrder))
	}

	private func memorySize(_ size: Double) -> String { "\(size.formatted())\u{00A0}GB" }

	private func versionName(_ id: String?) -> String? {
		guard let id else { return nil }
		return catalogue.parts.values.lazy.compactMap { $0.variants?.first { $0.id == id } }.first?.name
	}

	private func spoken(_ group: MemoryByStorage, memoryToOrder: Set<Double>, storageToOrder: Set<Double>) -> String {
		func list(_ sizes: [Double], _ ordered: Set<Double>, _ name: (Double) -> String) -> String {
			sizes.map { name($0) + (ordered.contains($0) ? " configure-to-order" : "") }.formatted(.list(type: .or))
		}
		let memory = list(group.memory, memoryToOrder, memorySize)
		let storage = list(group.storage, storageToOrder, formatter.storageSize)
		let version = versionName(group.variant).map { ", \($0)," } ?? ""
		return "\(memory) of memory\(version) with \(storage) of storage"
	}
}

private struct SizeCapsule: View {
	let text: String
	let isToOrder: Bool
	var isProminent = false

	var body: some View {
		Text(verbatim: text)
			.font(.callout.monospaced().weight(isProminent ? .semibold : .regular))
			.fixedSize()
			.padding(.horizontal, 9)
			.padding(.vertical, 4)
			.background(.quaternary.opacity(isToOrder ? 0 : 1), in: .capsule)
			.overlay { if isToOrder { Capsule().strokeBorder(.tertiary) } }
	}
}

/// Sizes side by side, starting another line when there's no more room.
private struct WrappingRow: Layout {
	var spacing: CGFloat = 6
	let isTrailing: Bool

	private struct Line {
		var items: [(index: Int, size: CGSize)] = []
		var width: CGFloat = 0
		var height: CGFloat = 0
	}

	private func lines(_ subviews: Subviews, width: CGFloat) -> [Line] {
		subviews.indices.reduce(into: [Line()]) { lines, index in
			let size = subviews[index].sizeThatFits(.unspecified)
			if !lines[lines.count - 1].items.isEmpty, lines[lines.count - 1].width + spacing + size.width > width {
				lines.append(Line())
			}
			let gap = lines[lines.count - 1].items.isEmpty ? 0 : spacing
			lines[lines.count - 1].width += gap + size.width
			lines[lines.count - 1].height = max(lines[lines.count - 1].height, size.height)
			lines[lines.count - 1].items.append((index, size))
		}
	}

	func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
		let lines = lines(subviews, width: proposal.width ?? .infinity)
		let height = lines.map(\.height).reduce(0, +) + spacing * CGFloat(lines.count - 1)
		return CGSize(width: lines.map(\.width).max() ?? 0, height: height)
	}

	func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
		var y = bounds.minY
		// Rounding can make the width a hair less than was asked for, which would push the last size down.
		for line in lines(subviews, width: bounds.width + 0.5) {
			var x = isTrailing ? bounds.maxX - line.width : bounds.minX
			for item in line.items {
				subviews[item.index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(item.size))
				x += item.size.width + spacing
			}
			y += line.height + spacing
		}
	}
}
