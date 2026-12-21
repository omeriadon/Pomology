import SwiftUI

/// Bookmarking, for menus and toolbars. It never asks about colour.
struct BookmarkButton<Item: Ownable>: View {
	@Environment(SavedLibrary.self) private var saved
	let item: Item

	var body: some View {
		let isBookmarked = saved.isBookmarked(item)
		Button(isBookmarked ? "Remove Bookmark" : "Bookmark", systemImage: isBookmarked ? "bookmark.slash" : "bookmark") {
			saved.toggleBookmark(for: item)
		}
	}
}
