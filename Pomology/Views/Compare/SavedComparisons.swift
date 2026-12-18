import Defaults
import SwiftData
import SwiftUI

/// The sheets Compare can show. Each knows the button it zooms out of.
enum CompareSheet: Identifiable, Hashable {
	/// Names the comparison on screen, or renames it if it's already saved.
	case save
	/// Every saved comparison. `source` is the button that opened it.
	case saved(source: String)

	var id: String {
		switch self {
			case .save:
				"save"
			case let .saved(source):
				"saved.\(source)"
		}
	}

	var sourceID: String {
		switch self {
			case .save:
				CompareSheet.saveSourceID
			case let .saved(source):
				source
		}
	}

	static let saveSourceID = "compare.save"
	static let savedHeaderSourceID = "compare.saved.header"
	static let savedEmptySourceID = "compare.saved.empty"
}

extension View {
	/// The sheet grows out of the button that opened it. The Mac has no zoom transition, so it keeps its own.
	func compareSheetSource(_ id: String, in namespace: Namespace.ID) -> some View {
		matchedTransitionSource(id: id, in: namespace)
	}

	func compareSheetZoom(from id: String, in namespace: Namespace.ID) -> some View {
		#if os(iOS)
			navigationTransition(.zoom(sourceID: id, in: namespace))
		#else
			self
		#endif
	}
}

/// Saves the comparison on screen. Filled once it's saved, and then opens the same sheet to rename or delete it.
struct SaveComparisonButton: View {
	@Query private var comparisons: [SavedComparison]
	let category: DeviceCategory
	let deviceIDs: [String]
	let namespace: Namespace.ID
	let open: (CompareSheet) -> Void

	var body: some View {
		let isSaved = comparisons.contains { comparison in
			comparison.matches(deviceIDs, in: category)
		}
		Button(isSaved ? "Edit Saved Comparison" : "Save Comparison", systemImage: isSaved ? "bookmark.fill" : "bookmark") {
			open(.save)
		}
		.labelStyle(.iconOnly)
		.buttonStyle(.plain)
		.foregroundStyle(isSaved ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
		.compareSheetSource(CompareSheet.saveSourceID, in: namespace)
		.accessibilityLabel(isSaved ? "Edit Saved Comparison" : "Save Comparison")
	}
}

/// Opens the list of saved comparisons. Shows nothing until one is saved.
struct SavedComparisonsButton: View {
	@Query private var comparisons: [SavedComparison]
	let sourceID: String
	let namespace: Namespace.ID
	var isProminent = false
	let open: (CompareSheet) -> Void

	var body: some View {
		if !comparisons.isEmpty {
			if isProminent {
				button
					.buttonStyle(.bordered)
			} else {
				button
					.labelStyle(.iconOnly)
					.buttonStyle(.plain)
					.foregroundStyle(.secondary)
			}
		}
	}

	private var button: some View {
		Button("Saved Comparisons", systemImage: "square.stack") {
			open(.saved(source: sourceID))
		}
		.compareSheetSource(sourceID, in: namespace)
		.accessibilityLabel("Saved Comparisons")
		.accessibilityHint("Shows the comparisons you've saved")
	}
}

/// Names the comparison on screen. If it's already saved, renames or deletes it instead.
struct SaveComparisonSheet: View {
	@Environment(\.dismiss) private var dismiss
	@Environment(\.modelContext) private var context
	@Query private var comparisons: [SavedComparison]
	@State private var name = ""
	@State private var hasLoaded = false
	let category: DeviceCategory
	let devices: [Device]

	private var deviceIDs: [String] {
		devices.map(\.id)
	}

	/// Every saved copy of this comparison. iCloud can leave two, so all of them change together.
	private var existing: [SavedComparison] {
		comparisons.filter { comparison in
			comparison.matches(deviceIDs, in: category)
		}
	}

	private var defaultName: String {
		devices.map(\.name).joined(separator: " vs ")
	}

	private var trimmedName: String {
		name.trimmingCharacters(in: .whitespacesAndNewlines)
	}

	var body: some View {
		List {
			Section {
				TextField("Name", text: $name, prompt: Text(defaultName))
					.submitLabel(.done)
					.onSubmit {
						save()
					}
					.accessibilityLabel("Comparison name")
			} footer: {
				Text(devices.map(\.name).formatted(.list(type: .and)))
			}
			if !existing.isEmpty {
				Section {
					Button("Delete Saved Comparison", systemImage: "trash", role: .destructive) {
						delete()
					}
					.accessibilityLabel("Delete saved comparison")
				}
			}
		}
		.navigationTitle(existing.isEmpty ? "Save Comparison" : "Saved Comparison")
		.toolbarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .cancellationAction) {
				Button(role: .cancel) {
					dismiss()
				}
				.accessibilityLabel("Cancel")
			}
			ToolbarItem(placement: .confirmationAction) {
				Button("Save", systemImage: "checkmark", role: .confirm) {
					save()
				}
				.labelStyle(.iconOnly)
				.buttonStyle(.glassProminent)
				.accessibilityLabel(existing.isEmpty ? "Save comparison" : "Save name")
			}
		}
		.onAppear {
			guard !hasLoaded else { return }
			hasLoaded = true
			name = existing.first?.name ?? ""
		}
		#if os(macOS)
		.frame(minWidth: 380, minHeight: 240)
		#endif
	}

	private func save() {
		let finalName = trimmedName.isEmpty ? defaultName : trimmedName
		if existing.isEmpty {
			context.insert(SavedComparison(name: finalName, category: category, deviceIDs: deviceIDs))
		} else {
			for comparison in existing {
				comparison.name = finalName
				// Keeps the columns in the order they're shown now.
				comparison.deviceIDs = deviceIDs
			}
		}
		try? context.save()
		dismiss()
	}

	private func delete() {
		for comparison in existing {
			context.delete(comparison)
		}
		try? context.save()
		dismiss()
	}
}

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
							row(comparison, in: category)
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

	private func row(_ comparison: SavedComparison, in category: DeviceCategory) -> some View {
		let devices = comparison.deviceIDs.compactMap(catalogue.device)
		let isShown = comparison.matches(browser.comparedIDs(for: category), in: category)
		return Button {
			open(devices, in: category)
		} label: {
			HStack {
				VStack(alignment: .leading, spacing: 2) {
					Text(comparison.name)
						.foregroundStyle(.primary)
					Text(devices.map(\.name).formatted(.list(type: .and)))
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
		.buttonStyle(.plain)
		.disabled(devices.isEmpty)
		.accessibilityLabel("\(comparison.name), \(devices.map(\.name).formatted(.list(type: .and)))")
		.accessibilityHint("Opens this comparison")
		.swipeActions {
			Button("Delete", systemImage: "trash", role: .destructive) {
				delete(comparison)
			}
		}
		.contextMenu {
			Button("Delete", systemImage: "trash", role: .destructive) {
				delete(comparison)
			}
		}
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
