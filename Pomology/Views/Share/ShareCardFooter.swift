import SwiftUI

/// The app's icon and name, in the bottom right of every card.
struct ShareCardFooter: View {
	var large = false

	var body: some View {
		HStack(spacing: large ? 8 : 6) {
			Image("Icon")
				.resizable()
				.scaledToFit()
				.frame(width: large ? 26 : 18, height: large ? 26 : 18)
				.clipShape(.rect(cornerRadius: large ? 6 : 4, style: .continuous))
			Text("Pomology")
				.fontWeight(.semibold)
		}
		.font(.system(large ? .callout : .footnote, design: .monospaced))
		.foregroundStyle(.secondary)
		.frame(maxWidth: .infinity, alignment: .trailing)
	}
}
