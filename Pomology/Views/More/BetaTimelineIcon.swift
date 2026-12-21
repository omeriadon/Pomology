import SwiftUI

/// The system's icon where the catalogue has the system, otherwise the platform's symbol.
struct BetaTimelineIcon: View {
	@Environment(\.catalogue) private var catalogue
	let timeline: BetaTimeline
	let size: CGFloat

	var body: some View {
		if let system = catalogue.system(timeline.systemID) {
			SystemIcon(system: system, size: size)
		} else {
			Image(systemName: timeline.platform.symbol)
				.font(.system(size: size * 0.55))
				.foregroundStyle(.tint)
				.frame(width: size, height: size)
				.accessibilityHidden(true)
		}
	}
}
