import SwiftData
import SwiftUI

struct ClearBookmarksSection: View {
	@Query private var saved: [SavedDevice]
	@State private var confirmsClearing = false

	var body: some View {
		Section {
			Button("Clear Bookmarks", role: .destructive) { confirmsClearing = true }
				.disabled(!saved.contains(where: \.isBookmarked))
				.confirmationDialog("Clear all bookmarks?", isPresented: $confirmsClearing) {
					Button("Clear Bookmarks", role: .destructive) {
						for device in saved where device.isBookmarked { device.isBookmarked = false }
					}
				}
				.findable(.clearBookmarks)
		}
	}
}
