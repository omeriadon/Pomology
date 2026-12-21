import SwiftUI

/// The marks in the corner of a band you own or have bookmarked.
struct BandMarks: View {
	@Environment(SavedLibrary.self) private var saved
	let band: Band

	var body: some View {
		let isOwned = saved.isOwned(band)
		let isBookmarked = saved.isBookmarked(band)
		if isOwned || isBookmarked {
			HStack(spacing: 4) {
				SavedMarks(isOwned: isOwned, isBookmarked: isBookmarked)
			}
			.padding(5)
			.background(.background, in: .capsule)
			.padding(6)
		}
	}
}
