import SwiftUI

/// Memory and storage in one row, for devices where the storage size decides how much memory there is.
/// Each memory size has a line with the storage sizes it's sold with.
struct MemoryStorageRow: View {
	@Environment(\.catalogue) private var catalogue
	let row: SpecRow
	let groups: [MemoryByStorage]
	/// The rows this one stands in for.
	static let absorbedKeys: Set = ["storage", "storageOptions"]

	private var formatter: SpecFormatter { SpecFormatter(units: .metric, catalogue: catalogue) }

	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			HStack(spacing: 16) {
				Text("Memory")
				Spacer(minLength: 0)
				Text("Storage")
			}
			.foregroundStyle(.secondary)
			.accessibilityHidden(true)
			VStack(spacing: 18) {
				ForEach(groups, id: \.self) { group in
					line(group)
				}
			}
		}
		.padding(.vertical, 9)
		.contextMenu {
			if let source = row.source {
				Link(destination: source.url) { Label("Open Source", systemImage: "safari") }
			}
		}
	}

	private func line(_ group: MemoryByStorage) -> some View {
		HStack(alignment: .firstTextBaseline, spacing: 16) {
			VStack(alignment: .leading, spacing: 2) {
				sizes(group.memory, name: memorySize)
				if let version = versionName(group.variant) {
					// A line each for CPU and GPU, so "10-core" never splits.
					Text(verbatim: version.replacing(", ", with: "\n"))
						.font(.footnote.monospaced())
						.foregroundStyle(.secondary)
				}
			}
			Spacer(minLength: 0)
			sizes(group.storage, name: formatter.storageSize)
				.multilineTextAlignment(.trailing)
		}
		.accessibilityElement(children: .ignore)
		.accessibilityLabel(spoken(group))
	}

	private func sizes(_ sizes: [Double], name: (Double) -> String) -> some View {
		Text(verbatim: sizes.map(name).joined(separator: ", "))
			.fontDesign(.monospaced)
			.fixedSize(horizontal: false, vertical: true)
	}

	private func memorySize(_ size: Double) -> String { "\(size.formatted())\u{00A0}GB" }

	private func versionName(_ id: String?) -> String? {
		guard let id else { return nil }
		return catalogue.parts.values.lazy.compactMap { $0.variants?.first { $0.id == id } }.first?.name
	}

	private func spoken(_ group: MemoryByStorage) -> String {
		let memory = group.memory.map(memorySize).formatted(.list(type: .or))
		let storage = group.storage.map(formatter.storageSize).formatted(.list(type: .or))
		let version = versionName(group.variant).map { ", \($0)," } ?? ""
		return "\(memory) of memory\(version) with \(storage) of storage"
	}
}
