import SwiftData
import SwiftUI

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
