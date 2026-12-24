import SwiftUI

/// One row in any catalogue or collection list: a square image, the title, and an optional inline note.
/// Every list uses this so row heights and artwork sizes match across devices, accessories, bands, chips and software.
struct CatalogueRow<Art: View>: View {
	@Environment(\.listImageSize) private var imageSize
	let title: String
	var detail: String?
	/// Smaller lines under the title.
	var lines: [String] = []
	var isOwned = false
	var isBookmarked = false
	var showsChevron = false
	/// Off for chips, whose tiles have square corners of their own.
	var roundsArt = true
	/// Off when no row in the list has a picture.
	var showsArt = true
	@ViewBuilder let art: (CGFloat) -> Art

	var body: some View {
		let side = imageSize.length
		let inset = imageSize.artInset
		let artSide = side - inset * 2
		HStack(spacing: 14) {
			// Rounded at the artwork's own edge. Clipping outside the padding only shaves its corners off.
			if showsArt {
				art(artSide)
					.frame(width: artSide, height: artSide)
					.clipShape(.rect(cornerRadius: roundsArt ? artSide * 0.22 : 0, style: .continuous))
					.padding(inset)
			}
			VStack(alignment: .leading, spacing: 2) {
				HStack(spacing: 6) {
					titleText
						.lineLimit(2)
					SavedMarks(isOwned: isOwned, isBookmarked: isBookmarked)
				}
				ForEach(lines, id: \.self) { line in
					Text(line)
						.font(.caption)
						.foregroundStyle(.secondary)
				}
			}
			.padding(.vertical, lines.isEmpty ? 0 : 8)
			Spacer(minLength: 0)
			if showsChevron {
				Image(systemName: "chevron.right")
					.font(.footnote.weight(.semibold))
					.foregroundStyle(.tertiary)
					.accessibilityHidden(true)
			}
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
