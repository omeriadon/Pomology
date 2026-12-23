import SwiftUI

/// Memory and storage in one row, for devices where the storage size decides how much memory there is.
/// Each memory size has a line with the storage sizes it's sold with.
struct MemoryStorageRow: View {
	@Environment(\.catalogue) private var catalogue
	let row: SpecRow
	let groups: [MemoryByStorage]
	/// The configure-to-order rows beside this one, whose sizes are grey. Macs only.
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
		VStack(alignment: .leading, spacing: 8) {
			HStack(spacing: 16) {
				Text("Memory")
				Spacer(minLength: 0)
				Text("Storage")
			}
			.foregroundStyle(.secondary)
			.accessibilityHidden(true)
			ForEach(groups, id: \.self) { group in
				line(group, memoryToOrder: memoryToOrder, storageToOrder: storageToOrder)
			}
			if !memoryToOrder.isEmpty || !storageToOrder.isEmpty {
				Text("Sizes in grey are configure-to-order.")
					.font(.footnote)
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
		HStack(alignment: .firstTextBaseline, spacing: 16) {
			VStack(alignment: .leading, spacing: 2) {
				sizes(group.memory, toOrder: memoryToOrder, name: memorySize)
				if let version = versionName(group.variant) {
					// A line each for CPU and GPU, so "10-core" never splits.
					Text(verbatim: version.replacing(", ", with: "\n"))
						.font(.footnote.monospaced())
						.foregroundStyle(.secondary)
				}
			}
			Spacer(minLength: 0)
			sizes(group.storage, toOrder: storageToOrder, name: formatter.storageSize)
				.multilineTextAlignment(.trailing)
		}
		.accessibilityElement(children: .ignore)
		.accessibilityLabel(spoken(group, memoryToOrder: memoryToOrder, storageToOrder: storageToOrder))
	}

	private func sizes(_ sizes: [Double], toOrder: Set<Double>, name: (Double) -> String) -> some View {
		var text = AttributedString()
		for size in sizes {
			var piece = AttributedString(name(size) + (size == sizes.last ? "" : ", "))
			if toOrder.contains(size) { piece.foregroundColor = .secondary }
			text += piece
		}
		return Text(text)
			.fontDesign(.monospaced)
			.fixedSize(horizontal: false, vertical: true)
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
