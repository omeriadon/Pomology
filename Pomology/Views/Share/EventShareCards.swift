import SwiftUI

/// An event that has happened.
struct EventShareCard: View {
	let event: PastEvent
	let title: String

	var body: some View {
		ShowcaseShareCard(title: title) {
			EventShareIcon(asset: event.icon?.asset)
		} lines: {
			Text(event.format.title)
			Text(eventDayTitle(event.day))
		}
	}
}

/// An event Apple has confirmed. It never says it's live, as a picture can't stop saying so.
struct ConfirmedEventShareCard: View {
	let event: ConfirmedEvent

	var body: some View {
		ShowcaseShareCard(title: event.title) {
			EventShareIcon(asset: event.icon?.asset)
		} lines: {
			Text([String(localized: "Confirmed"), event.format.title].joined(separator: " · "))
				.foregroundStyle(.white)
			Text(eventDayTitle(event.day))
			if let location = event.location {
				Text(location)
					.lineLimit(2)
			}
		}
	}
}

/// A predicted event, which says plainly that it's a guess.
struct UpcomingEventShareCard: View {
	let event: UpcomingEvent

	var body: some View {
		ShowcaseShareCard(title: event.title) {
			ShareCardPicture(artwork: nil, fallback: Image(systemName: "sparkles"), fallbackPadding: 60)
		} lines: {
			if let expected = event.expected {
				Text(expected.title)
			}
			Text("Event details not confirmed")
				.font(.system(.caption, design: .monospaced))
				.foregroundStyle(Color(white: 0.45))
				.padding(.top, 4)
		}
	}
}

/// The circular event icon, or the events symbol when there's none.
private struct EventShareIcon: View {
	let asset: String?

	var body: some View {
		if let image = ShareCardArtwork(asset: asset)?.readyImage {
			Image(decorative: image, scale: 1)
				.resizable()
				.scaledToFill()
				.frame(width: 180, height: 180)
				.clipShape(.circle)
				.overlay(Circle().strokeBorder(Color.secondary.opacity(0.18), lineWidth: 1))
		} else {
			ShareCardPicture(artwork: nil, fallback: Image(custom: AppTab.eventsSymbol), fallbackPadding: 55)
		}
	}
}
