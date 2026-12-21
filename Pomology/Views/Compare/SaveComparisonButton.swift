import SwiftData
import SwiftUI

/// Saves the comparison on screen. Filled once it's saved, and then opens the same sheet to rename or delete it.
struct SaveComparisonButton: View {
	@Query private var comparisons: [SavedComparison]
	let category: DeviceCategory
	let deviceIDs: [String]
	let namespace: Namespace.ID
	let open: (CompareSheet) -> Void

	private var isSaved: Bool {
		comparisons.contains { comparison in
			comparison.matches(deviceIDs, in: category)
		}
	}

	private var iconStyle: AnyShapeStyle {
		isSaved ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary)
	}

	var body: some View {
		let label = isSaved ? "Edit Saved Comparison" : "Save Comparison"
		Button(label, systemImage: isSaved ? "bookmark.fill" : "bookmark") {
			open(.save)
		}
		.labelStyle(.iconOnly)
		.buttonStyle(.plain)
		.foregroundStyle(iconStyle)
		.compareSheetSource(CompareSheet.saveSourceID, in: namespace)
		.accessibilityLabel(label)
	}
}
