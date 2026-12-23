import SwiftUI

/// The app's icon and name, in the bottom right of every card.
struct ShareCardFooter: View {
	var body: some View {
		HStack(spacing: 8) {
			Image("Icon")
				.resizable()
				.scaledToFit()
				.frame(width: 26, height: 26)
				.clipShape(.rect(cornerRadius: 6, style: .continuous))
			Text("Pomology")
				.fontWeight(.semibold)
		}
		.font(.system(.callout, design: .monospaced))
		.foregroundStyle(.secondary)
		.frame(maxWidth: .infinity, alignment: .trailing)
	}
}
