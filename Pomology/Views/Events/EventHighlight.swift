import SwiftUI

struct EventHighlight: View {
	let symbol: String
	let title: String
	let detail: String?

	var body: some View {
		HStack(alignment: .top, spacing: 14) {
			Image(systemName: symbol)
				.font(.title2)
				.foregroundStyle(.tint)
				.frame(width: 36)
				.accessibilityHidden(true)
			VStack(alignment: .leading, spacing: 3) {
				Text(title).font(.headline)
				if let detail {
					Text(detail).foregroundStyle(.secondary)
				}
			}
			Spacer(minLength: 0)
		}
		.contentShape(.rect)
		.accessibilityElement(children: .combine)
	}
}
