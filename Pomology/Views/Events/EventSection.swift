import SwiftUI

/// A titled block of an event's page, in the same column as other pages.
struct EventSection<Content: View>: View {
	var title: String?
	/// A small count beside the title.
	var detail: String?
	@ViewBuilder var content: Content

	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			if let title {
				HStack(alignment: .firstTextBaseline) {
					Text(title)
						.font(.title2.bold())
						.accessibilityAddTraits(.isHeader)
					if let detail {
						Text(detail)
							.font(.subheadline)
							.foregroundStyle(.secondary)
					}
				}
			}
			content
		}
		.frame(maxWidth: 680, alignment: .leading)
		.padding(.horizontal, 20)
		.frame(maxWidth: .infinity)
	}
}

extension View {
	/// A quiet rounded panel that groups the rows of one section.
	func eventCard() -> some View {
		padding(.horizontal, 16)
			.padding(.vertical, 12)
			.frame(maxWidth: .infinity, alignment: .leading)
			.background(.thinMaterial, in: .rect(cornerRadius: 22, style: .continuous))
			.overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(.primary.opacity(0.06), lineWidth: 1) }
	}
}
