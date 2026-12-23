import SwiftUI

/// One utility: its symbol, name and what it does.
struct UtilityShareCard: View {
	let kind: UtilityKind

	var body: some View {
		ShowcaseShareCard(title: kind.title) {
			ShareCardPicture(artwork: nil, fallback: Image(systemName: kind.symbol), fallbackPadding: 60)
		} lines: {
			Text(kind.summary)
				.lineLimit(4)
		}
	}
}
