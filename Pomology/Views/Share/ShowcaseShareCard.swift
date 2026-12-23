import SwiftUI

/// The look of a card for one thing: artwork on a white top, then its title and a few lines on a dark base.
/// It's always this look, whatever the app's appearance.
struct ShowcaseShareCard<Art: View, Lines: View>: View {
	let title: String
	/// How much of the card's height the white top takes.
	var artShare: CGFloat = 0.45
	/// Fills the card in place of the white and black, such as a system's wallpaper.
	var backdrop: CGImage?
	@ViewBuilder var art: Art
	/// Set in secondary monospaced type, one line each unless they say otherwise.
	@ViewBuilder var lines: Lines

	var body: some View {
		VStack(spacing: 0) {
			art
				.frame(maxWidth: .infinity)
				.frame(height: ShareCardLayout.size.height * artShare)
				.background(backdrop == nil ? Color.white : .clear)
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
				ShareCardFooter()
			}
			.foregroundStyle(.white)
			.padding(28)
			.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
			.background(backdrop == nil ? Color.black : .clear)
			.environment(\.colorScheme, .dark)
		}
		.frame(width: ShareCardLayout.size.width, height: ShareCardLayout.size.height)
		.background {
			if let backdrop {
				ShareCardBackdrop(image: backdrop, artShare: artShare)
			}
		}
		.clipShape(.rect(cornerRadius: 20, style: .continuous))
		// The same text size for everyone, so a card always fits its frame.
		.dynamicTypeSize(.large)
	}
}
