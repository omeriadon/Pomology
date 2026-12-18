import SwiftUI

/// The More section of the wide iPad sidebar: Events, Beta Timelines, Settings and About. Narrow windows reach them from All, the Mac from its menu bar.
struct MoreView: View {
	var selection: Binding<Route?>

	var body: some View {
		PromptList(selection: selection) {
			Label("Apple Events", image: AppTab.eventsSymbol)
				.pickable(Route.events)
			Label("Beta Timelines", systemImage: AppTab.betasSymbol)
				.pickable(Route.betas)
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
