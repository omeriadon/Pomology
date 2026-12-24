import SwiftUI

/// The list beside the sidebar.
struct ContentColumn: View {
	@Environment(Browser.self) private var browser
	let destination: SidebarDestination

	var body: some View {
		page
			// Mirrors the list out under the top bar and the glass sidebar beside it, as the page showcase does.
			.backgroundExtensionEffect(isEnabled: Self.extendsUnderSidebar)
	}

	@ViewBuilder private var page: some View {
		@Bindable var browser = browser
		switch destination {
			case let .category(category):
				DeviceCategoryContentColumn(category: category)
			case .software:
				SoftwareView(selection: $browser.detailSelection)
					.holdsToolbarSection()
			case .chips:
				ChipsView(selection: $browser.detailSelection)
					.holdsToolbarSection()
			case let .accessory(kind):
				AccessoryCategoryView(kind: kind, selection: $browser.detailSelection)
					.id(kind)
					.holdsToolbarSection()
			case let .collection(section):
				CollectionView(selection: $browser.detailSelection)
					.toolbarTitleView(section.title)
					.holdsToolbarSection()
			case .events, .betas, .glossary, .leadership, .services, .wallpapers, .environments, .search, .settings, .about:
				// Folded away: these pages fill the window.
				Color.clear
			case .utilities:
				UtilitiesView(selection: $browser.detailSelection)
					.holdsToolbarSection()
			#if DEBUG
				case .debug:
					DebugListView(selection: $browser.detailSelection)
						.holdsToolbarSection()
			#endif
		}
	}
}

private extension View {
	/// A Mac column with nothing in its part of the toolbar gets the next column's buttons over it. This takes up
	/// that part, so they stay over their own page.
	func holdsToolbarSection() -> some View {
		#if os(macOS)
			toolbar { ToolbarSpacer(.flexible, placement: .primaryAction) }
		#else
			self
		#endif
	}
}
