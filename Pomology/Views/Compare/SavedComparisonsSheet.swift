import Defaults
import SwiftData
import SwiftUI

/// Every saved comparison, by kind of device. Picking one opens it in Compare.
struct SavedComparisonsSheet: View {
	@Environment(\.dismiss) private var dismiss
	@Environment(\.modelContext) private var context
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Query(sort: \SavedComparison.savedAt, order: .reverse) private var comparisons: [SavedComparison]

	var body: some View {
		List {
			ForEach(DeviceCategory.allCases) { category in
				let saved = comparisons.filter { comparison in
					comparison.deviceCategory == category
				}
				if !saved.isEmpty {
					Section {
						ForEach(saved) { comparison in
							let devices = comparison.deviceIDs.compactMap(catalogue.device)
							let isShown = comparison.matches(browser.comparedIDs(for: category), in: category)
							SavedComparisonRow(
								comparison: comparison,
								devices: devices,
								isShown: isShown,
								onOpen: { open(devices, in: category) },
								onDelete: { delete(comparison) }
							)
						}
					} header: {
						Label(category.title, systemImage: category.symbol)
					}
				}
			}
		}
		.overlay {
			if comparisons.isEmpty {
				ContentUnavailableView {
					Label("No Saved Comparisons", systemImage: "square.stack")
				} description: {
					Text("Save a comparison to come back to it here.")
				}
			}
		}
		.navigationTitle("Saved Comparisons")
		.toolbarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .cancellationAction) {
				Button(role: .cancel) {
					dismiss()
				}
				.accessibilityLabel("Close")
			}
		}
		#if os(macOS)
		.frame(minWidth: 420, minHeight: 480)
		#endif
	}

	private func open(_ devices: [Device], in category: DeviceCategory) {
		browser.clearCompared(for: category)
		for device in devices.prefix(Browser.maximumCompared) {
			browser.toggleCompared(device)
		}
		if browser.category != category {
			browser.showDevices(category)
		}
		Defaults[.devicesMode] = .compare
		dismiss()
	}

	private func delete(_ comparison: SavedComparison) {
		context.delete(comparison)
		try? context.save()
	}
}

private struct SavedComparisonRow: View {
	let comparison: SavedComparison
	let devices: [Device]
	let isShown: Bool
	let onOpen: () -> Void
	let onDelete: () -> Void

	private var deviceNames: String {
		devices.map(\.name).formatted(.list(type: .and))
	}

	var body: some View {
		Button(action: onOpen) {
			rowContent
		}
		.buttonStyle(.plain)
		.disabled(devices.isEmpty)
		.accessibilityLabel("\(comparison.name), \(deviceNames)")
		.accessibilityHint("Opens this comparison")
		.swipeActions {
			deleteButton
		}
		.contextMenu {
			deleteButton
		}
	}

	private var rowContent: some View {
		HStack {
			VStack(alignment: .leading, spacing: 2) {
				Text(comparison.name)
					.foregroundStyle(.primary)
				Text(deviceNames)
					.font(.caption)
					.foregroundStyle(.secondary)
			}
			Spacer(minLength: 0)
			if isShown {
				Image(systemName: "checkmark")
					.foregroundStyle(.tint)
					.accessibilityLabel("Showing now")
			}
		}
		.contentShape(.rect)
	}

	private var deleteButton: some View {
		Button("Delete", systemImage: "trash", role: .destructive, action: onDelete)
	}
}
