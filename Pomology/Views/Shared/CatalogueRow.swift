import Defaults
import SwiftUI

/// One row in any catalogue or collection list: a square image, the title, and an optional inline note.
/// Every list uses this so row heights and artwork sizes match across devices, accessories, bands, chips and software.
struct CatalogueRow<Art: View>: View {
	@Default(.listImageSize) private var imageSize
	@Environment(\.colorScheme) private var colorScheme
	let title: String
	var detail: String?
	var isOwned = false
	var isBookmarked = false
	@ViewBuilder let art: (CGFloat) -> Art

	var body: some View {
		let side = imageSize.length
		HStack(spacing: 14) {
			art(side)
				.padding(imageSize.artInset(for: colorScheme))
				.frame(width: side, height: side)
				.clipShape(.rect(cornerRadius: imageSize.cornerRadius, style: .continuous))
			HStack(spacing: 6) {
				titleText
					.lineLimit(2)
				SavedMarks(isOwned: isOwned, isBookmarked: isBookmarked)
			}
			Spacer(minLength: 0)
		}
		.padding(.vertical, 4)
		.frame(maxWidth: .infinity, alignment: .leading)
		.contentShape(.rect)
	}

	@ViewBuilder private var titleText: some View {
		if let detail {
			Text("\(Text(title).font(.headline))  \(Text(detail).font(.caption).foregroundStyle(.secondary))")
		} else {
			Text(title)
				.font(.headline)
		}
	}
}
