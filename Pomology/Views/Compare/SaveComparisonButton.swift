import SwiftData
import SwiftUI

/// Saves the comparison on screen. Filled once it's saved, and then opens the same sheet to rename or delete it.
struct SaveComparisonButton: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Query private var comparisons: [SavedComparison]
	@Namespace private var sheets
	@State private var isShowing = false
	let category: DeviceCategory

	private static let sourceID = "compare.save"

	var body: some View {
		let devices = browser.comparedIDs(for: category).compactMap(catalogue.device)
		let isSaved = comparisons.contains { $0.matches(devices.map(\.id), in: category) }
		Button(isSaved ? "Edit Saved Comparison" : "Save Comparison", systemImage: isSaved ? "bookmark.fill" : "bookmark") {
			isShowing = true
		}
		.disabled(devices.count < 2)
		.compareSheetSource(Self.sourceID, in: sheets)
		.sheet(isPresented: $isShowing) {
			NavigationStack {
				SaveComparisonSheet(category: category, devices: devices)
			}
			.presentationDetents([.fraction(0.5)])
			.compareSheetZoom(from: Self.sourceID, in: sheets)
			.hidesTabBar()
		}
	}
}
