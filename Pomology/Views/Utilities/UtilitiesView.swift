import SwiftUI

/// The list of utilities. On iPhone and iPad it's a page like any other. On the Mac it's the sidebar of the Utilities window.
struct UtilitiesView: View {
	var body: some View {
		List {
			ForEach(UtilityKind.allCases) { kind in
				RouteLink(route: .utility(kind)) {
					UtilityRow(kind: kind)
				}
			}
		}
		.scrollContentBackground(.hidden)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.toolbarTitleView("Utilities")
	}
}
