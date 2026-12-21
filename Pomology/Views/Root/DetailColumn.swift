import SwiftUI

/// The page for what's picked in the list.
struct DetailColumn: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Environment(SavedLibrary.self) private var library
	let destination: SidebarDestination
	let showsListColumn: Bool

	var body: some View {
		if case let .category(category) = destination {
			DeviceCategoryDetailColumn(category: category, hasListColumn: showsListColumn)
		} else if let selected = browser.detailSelection,
		          browser.isListed(selected, in: destination, catalogue: catalogue, library: library)
		{
			// Keeps its place in the window as the page changes, so the page is updated rather than made again.
			NavigationStack {
				DestinationView(route: selected)
					.navigationDestination(for: Route.self, destination: { DestinationView(route: $0) })
			}
		} else {
			emptyDetail
		}
	}

	@ViewBuilder private var emptyDetail: some View {
		switch destination {
			case let .accessory(kind):
				ContentUnavailableView {
					Label { Text("No \(kind.title) Yet") } icon: { kind.icon }
				}
			case let .collection(section):
				// Bands open in a sheet, so a list of nothing but bands leaves this column empty.
				if library.bands(in: section, of: catalogue).isEmpty {
					ContentUnavailableView(section == .owned ? "No Devices Yet" : "No Bookmarks", systemImage: section.symbol)
				} else {
					ContentUnavailableView("Select an Item", systemImage: "sidebar.left")
				}
			default:
				ContentUnavailableView("Select an Item", systemImage: "sidebar.left")
		}
	}
}
