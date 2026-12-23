import SwiftUI

/// The look of a card for one thing: artwork on a white top, then its title and a few lines on a solid black base.
/// It's always this look, so it ignores the appearance the share sheet would otherwise offer.
struct ShowcaseShareCard<Art: View, Lines: View>: View {
	let title: String
	/// How much of the card's height the white top takes.
	var artShare: CGFloat = 0.45
	@ViewBuilder var art: Art
	/// Set in secondary monospaced type, one line each unless they say otherwise.
	@ViewBuilder var lines: Lines

	var body: some View {
		VStack(spacing: 0) {
			art
				.frame(maxWidth: .infinity)
				.frame(height: ShareCardLayout.size.height * artShare)
				.background(Color.white)
				// The artwork is the light version, whatever the app's appearance.
				.environment(\.colorScheme, .light)
			VStack(alignment: .leading, spacing: 8) {
				Text(title)
					.font(.system(size: 30, weight: .bold, design: .monospaced))
					.lineLimit(3)
					.minimumScaleFactor(0.6)
				VStack(alignment: .leading, spacing: 2) {
					lines
				}
				.font(.system(.body, design: .monospaced))
				.foregroundStyle(.secondary)
				.lineLimit(1)
				.minimumScaleFactor(0.8)
				Spacer(minLength: 12)
				ShareCardFooter(large: true)
			}
			.foregroundStyle(.white)
			.padding(28)
			.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
			.background(Color.black)
			.environment(\.colorScheme, .dark)
		}
		.frame(width: ShareCardLayout.size.width, height: ShareCardLayout.size.height)
		.clipShape(.rect(cornerRadius: 20, style: .continuous))
		// The same text size for everyone, so a card always fits its frame.
		.dynamicTypeSize(.large)
	}
}
