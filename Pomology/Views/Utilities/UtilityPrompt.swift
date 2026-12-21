import SwiftUI

/// What a utility shows before anything is picked.
struct UtilityPrompt: View {
	let title: String
	let symbol: String
	let message: String

	var body: some View {
		ContentUnavailableView {
			Label(title, systemImage: symbol)
		} description: {
			Text(message)
		}
		.frame(maxWidth: .infinity)
		.listRowBackground(Color.clear)
	}
}
