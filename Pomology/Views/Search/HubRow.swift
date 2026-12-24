import SwiftUI

/// A row on the Search screen: artwork, title and an optional note. It's separate from `CatalogueRow`, so changing it
/// leaves every other list alone.
struct HubRow<Art: View>: View {
	@Environment(\.replacesDetail) private var replacesDetail
	private let side: CGFloat = 32
	private let inset: CGFloat = 2

	let title: String
	var detail: String?
	var isOwned = false
	var isBookmarked = false
	/// Off for artwork with a shape of its own.
	var roundsArt = true
	/// Given the side length to draw the artwork at.
	@ViewBuilder let art: (CGFloat) -> Art

	var body: some View {
		let artSide = side - inset * 2
		HStack(spacing: 14) {
			art(artSide)
				.frame(width: artSide, height: artSide)
				.clipShape(.rect(cornerRadius: roundsArt ? artSide * 0.22 : 0, style: .continuous))
				.padding(inset)
			VStack(alignment: .leading, spacing: 2) {
				HStack(spacing: 6) {
					Text(title)
						.font(.headline)
						.lineLimit(2)
					SavedMarks(isOwned: isOwned, isBookmarked: isBookmarked)
				}
				if let detail {
					Text(detail)
						.font(.caption)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
			}
			Spacer(minLength: 0)
			if replacesDetail {
				Image(systemName: "chevron.right")
					.font(.footnote.weight(.semibold))
					.foregroundStyle(.tertiary)
					.accessibilityHidden(true)
			}
		}
		.padding(.vertical, 8)
		.frame(maxWidth: .infinity, alignment: .leading)
		.contentShape(.rect)
	}
}
