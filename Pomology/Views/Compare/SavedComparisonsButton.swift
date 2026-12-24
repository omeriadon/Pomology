import SwiftData
import SwiftUI

/// Opens the list of saved comparisons. Shows nothing until one is saved.
struct SavedComparisonsButton: View {
	@Query private var comparisons: [SavedComparison]
	@Namespace private var sheets
	@State private var isShowing = false

	private static let sourceID = "compare.saved"

	var body: some View {
		if !comparisons.isEmpty {
			Button("Saved Comparisons", systemImage: "square.stack") {
				isShowing = true
			}
			.buttonStyle(.bordered)
			.compareSheetSource(Self.sourceID, in: sheets)
			.accessibilityHint("Shows the comparisons you've saved")
			.sheet(isPresented: $isShowing) {
				NavigationStack {
					SavedComparisonsSheet()
				}
				.presentationDetents([.fraction(0.6), .large])
				.compareSheetZoom(from: Self.sourceID, in: sheets)
				.hidesTabBar()
			}
		}
	}
}
