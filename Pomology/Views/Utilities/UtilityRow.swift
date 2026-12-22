import SwiftUI

struct UtilityRow: View {
	@Environment(\.replacesDetail) private var replacesDetail
	let kind: UtilityKind

	var body: some View {
		HStack(spacing: 12) {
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
			if replacesDetail {
				Image(systemName: "chevron.right")
					.font(.footnote.weight(.semibold))
					.foregroundStyle(.tertiary)
					.accessibilityHidden(true)
			}
		}
		.contentShape(.rect)
		.padding(.vertical, 4)
	}
}
