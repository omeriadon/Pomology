import Defaults
import SwiftData
import SwiftUI

struct CompareOptionsMenu: View {
	@Environment(Browser.self) private var browser
	@Default(.differencesOnly) private var differencesOnly
	@Query private var comparisons: [SavedComparison]
	@State private var showsSaved = false
	let category: DeviceCategory

	var body: some View {
		Menu("Options", systemImage: "ellipsis") {
			Toggle("Only Show Differences", isOn: $differencesOnly)
			#if os(iOS)
				.menuActionDismissBehavior(.disabled)
			#endif
			if !comparisons.isEmpty {
				Button("Saved Comparisons", systemImage: "square.stack") {
					showsSaved = true
				}
			}
			if !browser.comparedIDs(for: category).isEmpty {
				Divider()
				Button("Clear Comparison", systemImage: "xmark", role: .destructive) {
					browser.clearCompared(for: category)
				}
			}
		}
		.haptic(.selection, trigger: differencesOnly)
		.sheet(isPresented: $showsSaved) {
			NavigationStack {
				SavedComparisonsSheet()
			}
			.presentationDetents([.fraction(0.6), .large])
			.hidesTabBar()
		}
	}
}
