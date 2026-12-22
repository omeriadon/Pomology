import SwiftUI

/// A row in the list of band families.
struct PartFamilyRow: View {
	@Environment(SavedLibrary.self) private var saved
	let part: Part

	var body: some View {
		CatalogueRow(title: part.name, isOwned: saved.isOwned(part)) { _ in
			BandPhoto(asset: part.chart?.bands.lazy.compactMap(\.image).first ?? part.images?.first?.asset)
		}
	}
}

/// The rows for some parts. Tagged for a sidebar selection, or links that push a part's page.
struct PartRows: View {
	@Environment(SavedLibrary.self) private var saved
	let parts: [Part]
	let selectable: Bool
	/// Set in My Devices and Bookmarks, where a swipe takes a row off the list.
	var section: CollectionSection?

	var body: some View {
		ForEach(parts) { part in
			let route = Route.part(part.id)
			let row = Group {
				if part.chart != nil {
					PartFamilyRow(part: part)
				} else {
					CatalogueRow(
						title: part.name,
						isOwned: section != .owned && saved.isOwned(part),
						isBookmarked: section != .bookmarks && saved.isBookmarked(part),
						roundsArt: !Part.Kind.chipKinds.contains(part.type)
					) { side in
						if Part.Kind.chipKinds.contains(part.type) {
							ChipBadge(name: part.name, fitting: side)
						} else {
							PartArt(part: part)
						}
					}
				}
			}
			Group {
				if selectable {
					row
						.listRowInsets(.catalogueRow)
				} else {
					RouteLink(route: route) { row }
				}
			}
			.swipeActions(edge: .trailing) {
				switch section {
					case .owned?:
						Button("I Don't Own This", systemImage: "checkmark.seal") { saved.disown(part) }
							.tint(.red)
					case .bookmarks?:
						Button("Remove Bookmark", systemImage: "bookmark.slash") { saved.toggleBookmark(for: part) }
							.tint(.orange)
					case nil:
						EmptyView()
				}
			}
			.accessoryMenu(part)
			.pickable(route, enabled: selectable)
		}
	}
}
