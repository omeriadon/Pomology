import SwiftUI

struct UtilityRow: View {
	let kind: UtilityKind

	var body: some View {
		Label {
			VStack(alignment: .leading, spacing: 2) {
				Text(kind.title)
					.font(.headline)
				Text(kind.summary)
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.lineLimit(2)
			}
		} icon: {
			Image(systemName: kind.symbol)
				.foregroundStyle(Color.appAccent)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.contentShape(.rect)
		.padding(.vertical, 4)
	}
}
