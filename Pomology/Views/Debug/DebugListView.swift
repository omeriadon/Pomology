#if DEBUG
	import SwiftUI

	/// The tuning panel's switch and every debug screen. It's a page from All, and the list column of a wide window.
	struct DebugListView: View {
		/// Given in a wide window, where the screen opens beside the list.
		var selection: Binding<Route?>?

		var body: some View {
			Group {
				if let selection {
					PromptList(selection: selection) {
						TuningPanelButton()
						ForEach(DebugScreen.allCases) { screen in
							Label(screen.title, systemImage: screen.symbol)
								.pickable(Route.debug(screen))
						}
					}
				} else {
					List {
						TuningPanelButton()
						ForEach(DebugScreen.allCases) { screen in
							RouteLink(route: .debug(screen)) {
								Label(screen.title, systemImage: screen.symbol)
							}
						}
					}
				}
			}
			.scrollContentBackground(.hidden)
			.scrollEdgeEffectStyle(.soft, for: .all)
			.toolbarTitleView("Debug")
		}
	}
#endif
