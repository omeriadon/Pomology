import Defaults
import SwiftUI

struct WideWindow: View {
	@Environment(Browser.self) private var browser
	@Default(.devicesMode) private var mode
	#if os(iOS)
		@State private var columnVisibility: NavigationSplitViewVisibility = .automatic
	#endif
	/// Only used on iPad, to decide how many columns fit. Not the width itself, so resizing doesn't redraw the columns.
	let isRoomy: Bool

	private var destination: SidebarDestination { browser.sidebarSelection ?? .category(browser.category) }

	/// Table and compare fill the window, beside the sidebar, without the list. So do pages of their own, such as
	/// Events, the Glossary and Settings.
	private var fillsWindow: Bool {
		switch destination {
			case .category: mode != .list
			case .events, .betas, .glossary, .leadership, .services, .wallpapers, .environments, .search, .settings, .about: true
			default: false
		}
	}

	var body: some View {
		columns
			.navigationSplitViewStyle(.balanced)
			.environment(\.isWideWindow, true)
		#if os(macOS)
			// No title in the toolbar: it splits the buttons into groups with a divider between them.
			.toolbar(removing: .title)
		#else
			.onChange(of: isRoomy, initial: true) { _, isRoomy in
				let target: NavigationSplitViewVisibility = isRoomy ? .all : .doubleColumn
				if columnVisibility != target { columnVisibility = target }
			}
		#endif
	}

	#if os(macOS)
		/// One split view for everything. Switching to another takes seconds, so the list column folds away instead.
		private var columns: some View {
			NavigationSplitView(columnVisibility: .constant(.all)) {
				SidebarColumn()
					.staysOpen(width: SidebarColumn.width)
					.removesSidebarBackground()
					.overlay(alignment: .trailing) { SidebarEdge() }
					.toolbar(removing: .sidebarToggle)
					.toolbar { HistoryButtons() }
			} content: {
				ContentColumn(destination: destination)
					.foldsColumn(fillsWindow, minimumWidth: Self.listWidth)
					.navigationSplitViewColumnWidth(min: Self.listWidth, ideal: 360, max: 460)
			} detail: {
				DetailColumn(destination: destination, showsListColumn: true)
					// With the list folded, this column runs on under the sidebar.
					.padding(.leading, fillsWindow ? SidebarColumn.width : 0)
					// Links swap this column rather than pushing another page onto it.
					.environment(\.replacesDetail, true)
			}
		}

		private static let listWidth: CGFloat = 274
	#else
		/// iPad can't fold the list column, so it swaps to a split view without one.
		@ViewBuilder private var columns: some View {
			if fillsWindow {
				NavigationSplitView(columnVisibility: $columnVisibility) {
					SidebarColumn()
						.toolbar { if isSidebarShown { HistoryButtons() } }
				} detail: {
					DetailColumn(destination: destination, showsListColumn: false)
						.toolbar { if !isSidebarShown { HistoryButtons() } }
						.environment(\.replacesDetail, true)
				}
			} else {
				NavigationSplitView(columnVisibility: $columnVisibility) {
					SidebarColumn()
						.toolbar { if isSidebarShown { HistoryButtons() } }
				} content: {
					ContentColumn(destination: destination)
						.navigationSplitViewColumnWidth(min: 334, ideal: 360, max: 460)
						.toolbar { if !isSidebarShown { HistoryButtons() } }
				} detail: {
					DetailColumn(destination: destination, showsListColumn: true)
						.environment(\.replacesDetail, true)
				}
			}
		}

		/// Back and forward live over the sidebar, and move to the next column when it's hidden.
		private var isSidebarShown: Bool {
			columnVisibility != .doubleColumn && columnVisibility != .detailOnly
		}
	#endif
}

#if os(macOS)
	/// The line between the sidebar and the next column, on displays that aren't Retina. AppKit's line is half a point
	/// wide, which is a whole pixel on Retina but rounds away to nothing at 1x.
	private struct SidebarEdge: View {
		@Environment(\.displayScale) private var displayScale

		var body: some View {
			if displayScale < 2 {
				Rectangle()
					.fill(.separator)
					.frame(width: 1)
					.ignoresSafeArea()
					.allowsHitTesting(false)
					.accessibilityHidden(true)
			}
		}
	}
#endif

/// Back and forward, which sit above the sidebar.
private struct HistoryButtons: ToolbarContent {
	var body: some ToolbarContent {
		#if os(macOS)
			// Pushes them to the trailing edge of the sidebar.
			ToolbarSpacer(.flexible, placement: .primaryAction)
		#endif
		ToolbarItemGroup(placement: .primaryAction) {
			BackButton()
			ForwardButton()
		}
	}
}

private struct BackButton: View {
	@Environment(Browser.self) private var browser

	var body: some View {
		Button("Back", systemImage: "chevron.backward") { browser.goBack() }
			.disabled(!browser.canGoBack)
	}
}

private struct ForwardButton: View {
	@Environment(Browser.self) private var browser

	var body: some View {
		Button("Forward", systemImage: "chevron.forward") { browser.goForward() }
			.disabled(!browser.canGoForward)
	}
}
