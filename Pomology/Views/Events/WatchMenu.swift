import SwiftUI

/// One button that opens the uploads of an event, on whichever services have one.
struct WatchMenu: View {
	let watch: PastEvent.WatchLinks

	var body: some View {
		Menu {
			if let url = watch.youtube {
				Link(destination: url) { Label("YouTube", systemImage: "arrowtriangle.forward.square.fill") }
			}
			if let url = watch.appleTV {
				Link(destination: url) { Label("Apple TV", systemImage: "appletv.fill") }
			}
			if let url = watch.podcasts {
				Link(destination: url) { Label { Text("Apple Podcasts") } icon: { Image(custom: "apple.podcasts") } }
			}
			if let url = watch.youtubeUnofficial {
				Link(destination: url) { Label("YouTube (Unofficial)", systemImage: "arrowtriangle.forward.square") }
			}
		} label: {
			Label("Watch", systemImage: "play.fill")
				.font(.subheadline.weight(.semibold))
		}
		.buttonStyle(.bordered)
		.buttonBorderShape(.capsule)
	}
}
