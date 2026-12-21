import SwiftUI

/// One button that opens Apple's own uploads of an event, on whichever services have one.
struct WatchMenu: View {
	let watch: PastEvent.WatchLinks

	var body: some View {
		Menu {
			if let url = watch.youtube {
				Link(destination: url) { Label("YouTube", systemImage: "play.rectangle.fill") }
			}
			if let url = watch.appleTV {
				Link(destination: url) { Label("Apple TV", systemImage: "appletv.fill") }
			}
			if let url = watch.podcasts {
				Link(destination: url) { Label("Apple Podcasts", systemImage: "headphones") }
			}
		} label: {
			Label("Watch", systemImage: "play.fill")
				.font(.subheadline.weight(.semibold))
		}
		.buttonStyle(.bordered)
		.buttonBorderShape(.capsule)
	}
}
