import SwiftUI

/// A landmark at the top of What Changed, such as the first iPad without a Home button. Most devices have none.
struct BreakthroughCard: View {
	let change: Change

	var body: some View {
		Label {
			Text(change.text)
				.font(.headline)
				.fixedSize(horizontal: false, vertical: true)
		} icon: {
			Image(systemName: change.symbol)
				.font(.title3.weight(.semibold))
		}
		// Black on these colours is easy to read in light and dark mode, so it doesn't follow the appearance.
		.foregroundStyle(.black)
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(.horizontal, 16)
		.padding(.vertical, 14)
		.background(Self.gradient, in: .rect(cornerRadius: 18, style: .continuous))
		.accessibilityElement(children: .ignore)
		.accessibilityLabel(Text("Breakthrough: \(change.text)"))
	}

	/// Sunrise colours, kept well away from Apple Intelligence's blue, purple and pink.
	private static let gradient = LinearGradient(
		colors: [
			Color(red: 1, green: 0.87, blue: 0.24),
			Color(red: 1, green: 0.69, blue: 0.16),
			Color(red: 1, green: 0.52, blue: 0.26),
		],
		startPoint: .topLeading,
		endPoint: .bottomTrailing
	)
}

#Preview {
	VStack(spacing: 14) {
		BreakthroughCard(change: Change(symbol: "apple.logo", text: "First Mac with Apple silicon", breakthrough: true))
		BreakthroughCard(change: Change(symbol: "ipad", text: "First iPad without a Home button, with Face ID and an edge-to-edge display", breakthrough: true))
	}
	.padding()
}
