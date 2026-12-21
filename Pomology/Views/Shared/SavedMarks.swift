import SwiftUI

/// The small marks beside a name in a list.
struct SavedMarks: View {
	var isOwned = false
	var isBookmarked = false

	var body: some View {
		if isOwned {
			Image(systemName: "checkmark.seal.fill")
				.font(.caption)
				.foregroundStyle(.tint)
				.accessibilityLabel("Owned")
		}
		if isBookmarked {
			Image(systemName: "bookmark.fill")
				.font(.caption)
				.foregroundStyle(.orange)
				.accessibilityLabel("Bookmarked")
		}
	}
}
