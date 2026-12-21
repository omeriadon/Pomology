import Defaults
import SwiftUI

struct CompareOptionsMenu: View {
	@Environment(Browser.self) private var browser
	@Default(.differencesOnly) private var differencesOnly
	@Default(.specVisibilityMode) private var specVisibilityMode
	@Default(.highlightsBetter) private var highlightsBetter
	let category: DeviceCategory

	var body: some View {
		Menu("Options", systemImage: "ellipsis") {
			Toggle("Only Show Differences", isOn: $differencesOnly)
			Toggle("Show Advanced Specs", isOn: Binding {
				specVisibilityMode == .advanced
			} set: { isOn in
				specVisibilityMode = isOn ? .advanced : .simple
			})
			Toggle("Highlight Better Values", isOn: $highlightsBetter)
			if !browser.comparedIDs(for: category).isEmpty {
				Divider()
				Button("Clear Comparison", systemImage: "xmark", role: .destructive) {
					browser.clearCompared(for: category)
				}
			}
		}
		#if os(iOS)
		.menuActionDismissBehavior(.disabled)
		#endif
		.haptic(.selection, trigger: differencesOnly)
		.haptic(.selection, trigger: specVisibilityMode)
		.haptic(.selection, trigger: highlightsBetter)
	}
}
