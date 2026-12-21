import SwiftData
import SwiftUI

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
