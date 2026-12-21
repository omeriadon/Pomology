import SwiftUI

/// Own and bookmark for one band, for its menus and its sheet.
struct BandActions: View {
	@Environment(SavedLibrary.self) private var saved
	let band: Band

	var body: some View {
		let isOwned = saved.isOwned(band)
		let isBookmarked = saved.isBookmarked(band)
		Button(isOwned ? "I Don't Own This" : "I Own This", systemImage: isOwned ? "checkmark.seal.fill" : "checkmark.seal") {
			saved.toggleOwned(band)
		}
		Button(isBookmarked ? "Remove Bookmark" : "Bookmark", systemImage: isBookmarked ? "bookmark.fill" : "bookmark") {
			saved.toggleBookmark(for: band)
		}
	}
}
