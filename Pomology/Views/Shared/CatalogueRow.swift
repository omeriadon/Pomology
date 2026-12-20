import Defaults
import SwiftUI

/// One row in any catalogue or collection list: a square image, the title, and an optional inline note.
/// Every list uses this so row heights and artwork sizes match across devices, accessories, bands, chips and software.
struct CatalogueRow<Art: View>: View {
	@Default(.listImageSize) private var imageSize
	@Environment(\.compactRows) private var isCompact
	let title: String
	var detail: String?
	var isOwned = false
	var isBookmarked = false
	@ViewBuilder let art: (CGFloat) -> Art

	var body: some View {
		let side = isCompact ? 32 : imageSize.length
		HStack(spacing: 14) {
			art(side)
				.padding(isCompact ? 2 : imageSize.artInset)
				.frame(width: side, height: side)
				.clipShape(.rect(cornerRadius: imageSize.cornerRadius, style: .continuous))
			HStack(spacing: 6) {
				titleText
					.lineLimit(2)
				SavedMarks(isOwned: isOwned, isBookmarked: isBookmarked)
			}
			Spacer(minLength: 0)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.contentShape(.rect)
		.listRowInsets(.catalogueRow)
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

extension EnvironmentValues {
	/// Shorter rows with small artwork, whatever image size is chosen in Settings.
	@Entry var compactRows = false
}

extension EdgeInsets {
	/// Row insets for catalogue rows. iOS has no vertical space, so the artwork sets each row's height. Mac gets some.
	static let catalogueRow: EdgeInsets = {
		#if os(macOS)
			let vertical: CGFloat = 6
		#else
			let vertical: CGFloat = 0
		#endif
		return EdgeInsets(top: vertical, leading: 20, bottom: vertical, trailing: 20)
	}()
}
