import SwiftUI

/// The background, padding and footer every share card has.
struct ShareCardFrame<Content: View>: View {
	let style: ShareCardStyle
	@ViewBuilder var content: () -> Content

	var body: some View {
		VStack(alignment: .leading, spacing: 0) {
			content()
			Spacer(minLength: 12)
			ShareCardFooter()
		}
		.padding(28)
		.frame(width: ShareCardLayout.size.width, height: ShareCardLayout.size.height, alignment: .topLeading)
		.background(background)
		// The same text size for everyone, so a card always fits its frame.
		.dynamicTypeSize(.large)
		.environment(\.colorScheme, style.colorScheme)
	}

	private var background: some View {
		ZStack {
			style == .dark ? Color(white: 0.07) : Color.white
			LinearGradient(
				colors: [.appAccent.opacity(style == .dark ? 0.32 : 0.18), .appAccent.opacity(0)],
				startPoint: .top,
				endPoint: .center
			)
		}
	}
}
