import SwiftUI

/// One update's betas: where it's up to and its latest build.
struct BetaTimelineShareCard: View {
	let timeline: BetaTimeline
	/// The catalogue's system for it, when it has one.
	let system: OperatingSystem?

	var body: some View {
		ShowcaseShareCard(title: timeline.title) {
			if let system {
				SystemShareIcon(system: system)
			} else {
				ShareCardPicture(artwork: nil, fallback: Image(systemName: timeline.platform.symbol))
			}
		} lines: {
			Text(timeline.status.title)
				.foregroundStyle(.white)
			if let latest = timeline.latest {
				Text(latest.isPredicted ? "\(latest.title) · Expected \(latest.dateText)" : "\(latest.title) · \(latest.dateText)")
					.lineLimit(2)
			}
		}
	}
}
