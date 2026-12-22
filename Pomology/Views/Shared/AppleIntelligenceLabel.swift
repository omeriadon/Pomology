import SwiftUI

/// Apple Intelligence and its symbol, with one bright gradient in its colours across the whole thing.
struct AppleIntelligenceLabel: View {
	private static let colours: [Color] = [
		Color(chipHex: 0xFF9A2E), Color(chipHex: 0xFF4B6E), Color(chipHex: 0xE04FD0),
		Color(chipHex: 0x9A63FF), Color(chipHex: 0x2F9BFF),
	]

	var body: some View {
		words
			.hidden()
			.overlay {
				// Masked as one, so the gradient runs from the symbol to the last letter.
				LinearGradient(colors: Self.colours, startPoint: .leading, endPoint: .trailing)
					.mask { words }
			}
			.accessibilityElement(children: .ignore)
			.accessibilityLabel("Supports Apple Intelligence")
	}

	private var words: some View {
		HStack(spacing: 7) {
			Image(systemName: "apple.intelligence")
			Text("Apple Intelligence")
		}
		.font(.headline)
	}
}
