import SwiftUI

/// The More section of the wide sidebar: Settings and About. Narrow windows reach them from All.
struct MoreView: View {
	var selection: Binding<Route?>

	var body: some View {
		List(selection: selection) {
			Label("Settings", systemImage: "gearshape")
				.tag(Route.settings)
			Label("About", systemImage: "info.circle")
				.tag(Route.about)
		}
		.scrollContentBackground(.hidden)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.toolbarTitleView("More")
	}
}
