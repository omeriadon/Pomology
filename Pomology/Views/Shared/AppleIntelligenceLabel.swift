import SwiftUI

/// Apple Intelligence and its symbol, with one bright gradient in its colours across the whole thing.
/// Grey and struck through on devices without it.
struct AppleIntelligenceLabel: View {
	let isSupported: Bool

	private static let colours: [Color] = [
		Color(chipHex: 0xFF9A2E), Color(chipHex: 0xFF4B6E), Color(chipHex: 0xE04FD0),
		Color(chipHex: 0x9A63FF), Color(chipHex: 0x2F9BFF),
	]

	var body: some View {
		Group {
			if isSupported {
				words
					.hidden()
					.overlay {
						// Masked as one, so the gradient runs from the symbol to the last letter.
						LinearGradient(colors: Self.colours, startPoint: .leading, endPoint: .trailing)
							.mask { words }
					}
			} else {
				struckWords
					.hidden()
					.overlay {
						// Masked as one, so the grey is even where the strike crosses the words.
						Rectangle()
							.fill(.quaternary)
							.mask { struckWords.foregroundStyle(.black) }
					}
			}
		}
		.accessibilityElement(children: .ignore)
		.accessibilityLabel(isSupported ? "Supports Apple Intelligence" : "Doesn’t support Apple Intelligence")
	}

	private var struckWords: some View {
		words
			// One line, so the strike always crosses the words.
			.lineLimit(1)
			.minimumScaleFactor(0.5)
			.padding(.horizontal, 3)
			.overlay {
				// Drawn rather than a text strikethrough, so it crosses the symbol too.
				Capsule()
					.frame(height: 1.5)
			}
	}

	private var words: some View {
		HStack(spacing: 7) {
			Image(systemName: "apple.intelligence")
			Text("Apple Intelligence")
		}
		.font(.headline)
	}
}
