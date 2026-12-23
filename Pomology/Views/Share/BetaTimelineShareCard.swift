import SwiftUI

/// One update's latest build: which it is, when it came out and everything new in it.
struct BetaTimelineShareCard: View {
	let timeline: BetaTimeline
	/// The catalogue's system for it, when it has one.
	let system: OperatingSystem?

	var body: some View {
		let latest = timeline.latest
		// A shorter top than other cards, to leave room for what's new.
		ShowcaseShareCard(title: title, artShare: 0.3) {
			if let system {
				SystemShareIcon(system: system, size: 116)
			} else {
				ShareCardPicture(artwork: nil, fallback: Image(systemName: timeline.platform.symbol), fallbackPadding: 28)
			}
		} lines: {
			if let latest {
				Text(latest.isPredicted ? "Expected \(latest.dateText)" : latest.dateText)
			}
			let changes = Self.changes(in: timeline)
			if !changes.isEmpty {
				// One text, so a long list shrinks evenly to fit.
				Text(verbatim: changes)
					.font(.system(.caption, design: .monospaced))
					.foregroundStyle(.white)
					.lineLimit(nil)
					.minimumScaleFactor(0.5)
					.padding(.top, 8)
			}
		}
	}

	/// The update and its latest build, such as "iOS 27.4 db1".
	private var title: String {
		[timeline.title, timeline.latest?.shortTitle].compactMap(\.self).joined(separator: " ")
	}

	/// What the latest build changed, one to a line. Empty when nothing is recorded.
	static func changes(in timeline: BetaTimeline) -> String {
		(timeline.latest?.changes ?? []).map { "• \($0.text)" }.joined(separator: "\n")
	}
}

private extension BetaTimeline.Build {
	/// Such as "db1", "pb2" or "rc". Nil for the release, which needs no more than the version.
	var shortTitle: String? {
		let name: String
		switch stage {
			case .developerBeta: name = "db\(number ?? 1)"
			case .publicBeta: name = "pb\(number ?? 1)"
			case .releaseCandidate: name = number.map { "rc\($0)" } ?? "rc"
			case .release: return nil
		}
		return revision.map { "\(name) v\($0)" } ?? name
	}
}
