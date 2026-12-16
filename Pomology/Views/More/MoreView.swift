import SwiftUI

/// The More section of the wide iPad sidebar: Settings and About. Narrow windows reach them from All, the Mac from its menu bar.
struct MoreView: View {
	var selection: Binding<Route?>

	var body: some View {
		PromptList(selection: selection) {
			Label("Settings", systemImage: "gearshape")
				.pickable(Route.settings)
			Label("About", systemImage: "info.circle")
				.pickable(Route.about)
		}
		.scrollContentBackground(.hidden)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.toolbarTitleView("More")
	}
}
