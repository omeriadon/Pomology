import SwiftUI

/// A card on a device page linking to the Apple Event or press release where it was announced.
struct LaunchEventCard: View {
	let event: PastEvent

	private var title: String {
		event.name?.value.string ?? event.title
	}

	var body: some View {
		let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
		VStack(alignment: .leading, spacing: 10) {
			Text("Announced At")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
				.textCase(.uppercase)
				.tracking(0.8)
				.accessibilityAddTraits(.isHeader)
			RouteLink(route: .event(event.id)) {
				HStack(spacing: 16) {
					if event.icon != nil {
						EventIcon(event: event, size: 72, quality: .large)
							.accessibilityHidden(true)
					}
					VStack(alignment: .leading, spacing: 4) {
						EventKicker(format: event.format)
						Text(title)
							.font(.title2.bold())
							.multilineTextAlignment(.leading)
							.fixedSize(horizontal: false, vertical: true)
						Text(eventDayTitle(event.day))
							.font(.subheadline)
							.foregroundStyle(.secondary)
					}
					Spacer(minLength: 0)
					Image(systemName: "chevron.right")
						.font(.headline)
						.foregroundStyle(.secondary)
						.accessibilityHidden(true)
				}
				.padding(16)
				.background(.primary.opacity(0.06), in: shape)
				.overlay { shape.strokeBorder(.primary.opacity(0.1), lineWidth: 2) }
				.contentShape(shape)
				.accessibilityElement(children: .combine)
			}
		}
	}
}
