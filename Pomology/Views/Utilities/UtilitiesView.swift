import SwiftUI

/// The list of utilities. On iPhone and iPad it's a page like any other, or the list column of a wide window. On the Mac
/// it's also the sidebar of the Utilities window.
struct UtilitiesView: View {
	/// Given where the utility opens beside the list.
	var selection: Binding<Route?>?

	var body: some View {
		Group {
			if let selection {
				PromptList(selection: selection) {
					ForEach(UtilityKind.allCases) { kind in
						UtilityRow(kind: kind)
							.pickable(Route.utility(kind))
					}
				}
			} else {
				List {
					ForEach(UtilityKind.allCases) { kind in
						RouteLink(route: .utility(kind)) {
							UtilityRow(kind: kind)
						}
					}
				}
			}
		}
		.scrollContentBackground(.hidden)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.toolbarTitleView("Utilities")
	}
}
