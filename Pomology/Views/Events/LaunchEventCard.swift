import SwiftUI

/// A card on a device page linking to the Apple Event or press release where it was announced.
struct LaunchEventCard: View {
	let event: PastEvent

	private var title: String {
		event.name?.value.string ?? event.title
	}

	var body: some View {
		RouteLink(route: .event(event.id)) {
			ShowcaseCardBody(
				title: title,
				subtitle: eventDayTitle(event.day),
				showsPictures: event.invite != nil
			) {
				EventKicker(format: event.format)
			} pictures: {
				if let invite = event.invite {
					ShowcasePicture(asset: invite.asset)
						.clipShape(.rect(cornerRadius: 10, style: .continuous))
				}
			}
			.accessibilityElement(children: .combine)
		}
	}
}
