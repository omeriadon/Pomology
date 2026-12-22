import SwiftUI

/// A timeline's row: the system's icon, the update, and its newest build.
struct BetaTimelineRow: View {
	let timeline: BetaTimeline
	var showsChevron = false

	var body: some View {
		RouteLink(route: .betaTimeline(timeline.id)) {
			CatalogueRow(title: timeline.title, detail: detail, showsChevron: showsChevron) { side in
				BetaTimelineIcon(timeline: timeline, size: side)
			}
		}
		.accessibilityLabel(accessibilityText)
	}

	private var detail: String? {
		guard let latest = timeline.latest else { return nil }
		let date = latest.isPredicted ? "Expected \(latest.dateText)" : latest.dateText
		return "\(latest.title) · \(date)"
	}

	private var accessibilityText: String {
		guard let detail else { return timeline.title }
		return "\(timeline.title), \(detail)"
	}
}
