import SwiftUI

/// One line on a card, such as "Weight" and "206 g".
struct CardFact: Hashable {
	let label: String
	let value: String
}

/// The layout every card shares: artwork, a name and what it is, then three facts.
struct Card<Art: View>: View {
	let title: String
	let subtitle: String?
	let facts: [CardFact]
	let isCompact: Bool
	@ViewBuilder var art: () -> Art

	var body: some View {
		VStack(alignment: .leading, spacing: 12) {
			HStack(spacing: 14) {
				art()
					.frame(width: isCompact ? 48 : 84, height: isCompact ? 48 : 84)
					.accessibilityHidden(true)
				VStack(alignment: .leading, spacing: 3) {
					Text(title)
						.font(isCompact ? .headline : .title3.weight(.semibold))
						.lineLimit(2)
					if let subtitle {
						Text(subtitle)
							.font(.subheadline)
							.foregroundStyle(.secondary)
							.lineLimit(isCompact ? 1 : 2)
					}
				}
				Spacer(minLength: 0)
			}
			if !isCompact, !facts.isEmpty {
				Divider()
				VStack(spacing: 8) {
					ForEach(facts, id: \.self) { fact in
						HStack(alignment: .firstTextBaseline) {
							Text(fact.label)
								.foregroundStyle(.secondary)
							Spacer(minLength: 12)
							Text(fact.value)
								.fontDesign(.monospaced)
								.multilineTextAlignment(.trailing)
						}
						.font(.subheadline)
					}
				}
			}
		}
		.padding(16)
		.tint(.appAccent)
	}
}
