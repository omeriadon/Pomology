import SwiftUI

extension EnvironmentValues {
	/// Set in the detail column of a wide window, where links swap what it shows instead of growing a stack.
	@Entry var replacesDetail: Bool = false
}

/// A link to another screen. In a wide window it swaps the detail column, so the window's own back
/// and forward buttons step through it. In a narrow one it's pushed onto the stack as usual.
struct RouteLink<Label: View>: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.replacesDetail) private var replacesDetail
	@Environment(Browser.self) private var browser
	let route: Route
	var insets = EdgeInsets.catalogueRow
	@ViewBuilder var label: () -> Label

	var body: some View {
		link
			.buttonStyle(.plain)
			.listRowInsets(insets)
	}

	@ViewBuilder private var link: some View {
		if replacesDetail {
			Button {
				browser.open(route, in: catalogue)
			} label: {
				label()
			}
		} else {
			NavigationLink(value: route, label: label)
		}
	}
}
