import SwiftUI

#if os(macOS)
	/// The Utilities window: the list of utilities on the left and the one picked on the right.
	struct UtilitiesWindow: View {
		@Environment(Browser.self) private var browser
		@State private var selection: UtilityKind? = .identify
		@State private var columns = NavigationSplitViewVisibility.all

		var body: some View {
			NavigationSplitView(columnVisibility: $columns) {
				sidebar
			} detail: {
				detail
			}
			// The menu bar picks its utility here, whether the window was already open or not.
			.onChange(of: browser.requestedUtility, initial: true) { _, requested in
				guard let requested else { return }
				selection = requested
				browser.requestedUtility = nil
			}
		}

		private var sidebar: some View {
			List(UtilityKind.allCases, selection: $selection) { kind in
				UtilityRow(kind: kind)
					.tag(kind)
			}
			.navigationSplitViewColumnWidth(min: 260, ideal: 290, max: 360)
		}

		private var detail: some View {
			NavigationStack {
				if let selection {
					UtilityView(kind: selection)
						.id(selection)
						.navigationDestination(for: Route.self) { DestinationView(route: $0) }
				} else {
					ContentUnavailableView("Choose a Utility", systemImage: "wrench.and.screwdriver")
				}
			}
		}
	}
#endif
