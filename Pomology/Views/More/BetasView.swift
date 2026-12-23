import SwiftUI

/// Every beta timeline: what's in progress first, then what's expected, then what has shipped, a platform at a time.
struct BetasView: View {
	@Environment(\.catalogue) private var catalogue

	var body: some View {
		let timelines = catalogue.betaTimelines
		Group {
			if timelines.isEmpty {
				ContentUnavailableView(
					"No Beta Timelines",
					systemImage: AppTab.betasSymbol,
					description: Text("Betas show up here once they're in the catalogue.")
				)
			} else {
				BetaTimelinesList(timelines: timelines)
			}
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
		.requiresCatalogue(["systems"], title: "Beta Timelines")
		.toolbarTitleView("Beta Timelines")
	}
}

private struct BetaTimelinesList: View {
	let timelines: [BetaTimeline]

	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 28) {
				BetaTimelineGroup(title: "In Progress", rows: inProgress)
				BetaTimelineGroup(title: "Expected", rows: upcoming)
				ForEach(BetaTimeline.Platform.allCases) { platform in
					BetaTimelineGroup(
						title: "Released · \(platform.rawValue)",
						rows: released(for: platform)
					)
				}
			}
			.frame(maxWidth: 1000)
			.padding(.horizontal, 20)
			.padding(.vertical, 12)
			.frame(maxWidth: .infinity)
		}
	}

	private var inProgress: [BetaTimeline] {
		timelines.filter { $0.status == .inProgress }
	}

	private var upcoming: [BetaTimeline] {
		timelines.filter { $0.status == .upcoming }
	}

	private func released(for platform: BetaTimeline.Platform) -> [BetaTimeline] {
		timelines.filter { $0.status == .released && $0.platform == platform }
	}
}

private struct BetaTimelineGroup: View {
	let title: String
	let rows: [BetaTimeline]

	var body: some View {
		if !rows.isEmpty {
			VStack(alignment: .leading, spacing: 12) {
				Text(title)
					.font(.title2.bold())
					.accessibilityAddTraits(.isHeader)
				LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 12, alignment: .top)], spacing: 12) {
					ForEach(rows) { timeline in
						BetaTimelineCard(timeline: timeline)
					}
				}
			}
		}
	}
}

/// Where a timeline is in its life, worked out from its builds.
enum BetaStatus {
	case upcoming, inProgress, released

	var title: String {
		switch self {
			case .upcoming: String(localized: "Expected")
			case .inProgress: String(localized: "In beta")
			case .released: String(localized: "Released")
		}
	}

	var tint: Color {
		switch self {
			case .upcoming: .secondary
			case .inProgress: .orange
			case .released: .green
		}
	}
}

extension BetaTimeline {
	var status: BetaStatus {
		if isPredicted { return .upcoming }
		return builds.contains { $0.stage == .release && !$0.isPredicted } ? .released : .inProgress
	}

	/// The builds that have come out, oldest first.
	var comeOut: [Build] {
		builds.filter { !$0.isPredicted }
	}
}

extension BetaTimeline.Build {
	/// The day a build came out, for one with a full date.
	var day: Date? {
		let parts = date.split(separator: "-").compactMap { Int($0) }
		guard parts.count == 3 else { return nil }
		var calendar = Calendar(identifier: .gregorian)
		calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
		return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
	}

	var stageName: String {
		switch stage {
			case .developerBeta: "Developer beta"
			case .publicBeta: "Public beta"
			case .releaseCandidate: "Release candidate"
			case .release: "Release"
		}
	}

	var stageSymbol: String {
		switch stage {
			case .developerBeta: "hammer.fill"
			case .publicBeta: "person.2.fill"
			case .releaseCandidate: "flag.fill"
			case .release: "checkmark"
		}
	}

	var stageTint: Color {
		switch stage {
			case .developerBeta: .orange
			case .publicBeta: .blue
			case .releaseCandidate: .purple
			case .release: .green
		}
	}

	/// Such as "2 weeks ago", for a build that has come out.
	var relativeText: String? {
		guard !isPredicted, let day else { return nil }
		return day.formatted(.relative(presentation: .named))
	}
}

/// One mark per build, filled for those that have come out and dashed for predictions.
private struct BetaBuildStrip: View {
	let timeline: BetaTimeline

	var body: some View {
		HStack(spacing: 3) {
			ForEach(timeline.builds) { build in
				if build.isPredicted {
					Capsule()
						.strokeBorder(build.stageTint.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
						.frame(height: 6)
				} else {
					Capsule()
						.fill(build.stageTint)
						.frame(height: 6)
				}
			}
		}
		.frame(maxWidth: CGFloat(timeline.builds.count) * 22)
		.accessibilityHidden(true)
	}
}

/// A timeline as a card: the icon, where it's up to, its newest build and how long ago that was.
private struct BetaTimelineCard: View {
	let timeline: BetaTimeline

	var body: some View {
		// Formatting dates isn't free while scrolling, so the card and its spoken label share one go at it.
		let status = timeline.status
		let latest = timeline.latest
		let latestText = latest.map(latestText)
		let relative = latest?.relativeText
		RouteLink(route: .betaTimeline(timeline.id)) {
			HStack(alignment: .top, spacing: 14) {
				BetaTimelineIcon(timeline: timeline, size: 52)
				VStack(alignment: .leading, spacing: 6) {
					HStack(alignment: .firstTextBaseline) {
						Text(timeline.title)
							.font(.headline)
						Spacer(minLength: 4)
						BetaStatusBadge(status: status)
					}
					if let latestText {
						Text(latestText)
							.font(.subheadline)
							.foregroundStyle(.secondary)
						if let relative {
							Text(relative)
								.font(.caption)
								.foregroundStyle(.tertiary)
						}
					}
					BetaBuildStrip(timeline: timeline)
						.padding(.top, 2)
				}
				Image(systemName: "chevron.right")
					.font(.footnote.weight(.semibold))
					.foregroundStyle(.tertiary)
					.frame(maxHeight: .infinity)
					.accessibilityHidden(true)
			}
			.padding(14)
			.frame(maxWidth: .infinity, alignment: .leading)
			.background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 22, style: .continuous))
			.contentShape(.rect(cornerRadius: 22, style: .continuous))
		}
		.accessibilityElement(children: .combine)
		.accessibilityLabel([timeline.title, status.title, latestText, relative].compactMap(\.self).joined(separator: ", "))
	}

	private func latestText(_ latest: BetaTimeline.Build) -> String {
		latest.isPredicted ? "\(latest.title) · Expected \(latest.dateText)" : "\(latest.title) · \(latest.dateText)"
	}
}

#Preview("Beta timelines") {
	NavigationStack {
		BetasView()
	}
	.environment(Browser())
}
