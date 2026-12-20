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
				ScrollView {
					LazyVStack(alignment: .leading, spacing: 28) {
						group("In Progress", timelines.filter { $0.status == .inProgress })
						group("Expected", timelines.filter { $0.status == .upcoming })
						ForEach(BetaTimeline.Platform.allCases) { platform in
							group(
								"Released · \(platform.rawValue)",
								timelines.filter { $0.status == .released && $0.platform == platform }
							)
						}
					}
					.frame(maxWidth: 1000)
					.padding(.horizontal, 20)
					.padding(.vertical, 12)
					.frame(maxWidth: .infinity)
				}
			}
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
		.requiresCatalogue(["betas"], title: "Beta Timelines")
		.toolbarTitleView("Beta Timelines")
		.shareLinkToolbar(.betas, title: "Beta Timelines")
	}

	@ViewBuilder
	private func group(_ title: String, _ rows: [BetaTimeline]) -> some View {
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
			case .upcoming: "Expected"
			case .inProgress: "In beta"
			case .released: "Released"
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

/// Whole days from one date to another.
private func wholeDays(from start: Date, to end: Date) -> Int {
	Calendar(identifier: .gregorian).dateComponents([.day], from: start, to: end).day ?? 0
}

private func dayCount(_ days: Int) -> String {
	days == 1 ? "1 day" : "\(days) days"
}

/// A small coloured label for where a timeline is up to.
private struct BetaStatusBadge: View {
	let status: BetaStatus

	var body: some View {
		Text(status.title)
			.font(.caption.weight(.semibold))
			.foregroundStyle(status.tint)
			.padding(.horizontal, 8)
			.padding(.vertical, 3)
			.background(status.tint.opacity(0.15), in: .capsule)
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
		RouteLink(route: .betaTimeline(timeline.id)) {
			HStack(alignment: .top, spacing: 14) {
				BetaTimelineIcon(timeline: timeline, size: 52)
				VStack(alignment: .leading, spacing: 6) {
					HStack(alignment: .firstTextBaseline) {
						Text(timeline.title)
							.font(.headline)
						Spacer(minLength: 4)
						BetaStatusBadge(status: timeline.status)
					}
					if let latest = timeline.latest {
						Text(latestText(latest))
							.font(.subheadline)
							.foregroundStyle(.secondary)
						if let relative = latest.relativeText {
							Text(relative)
								.font(.caption)
								.foregroundStyle(.tertiary)
						}
					}
					BetaBuildStrip(timeline: timeline)
						.padding(.top, 2)
				}
			}
			.padding(14)
			.frame(maxWidth: .infinity, alignment: .leading)
			.background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 22, style: .continuous))
			.contentShape(.rect(cornerRadius: 22, style: .continuous))
		}
		.accessibilityElement(children: .combine)
		.accessibilityLabel(accessibilityText)
	}

	private func latestText(_ latest: BetaTimeline.Build) -> String {
		latest.isPredicted ? "\(latest.title) · Expected \(latest.dateText)" : "\(latest.title) · \(latest.dateText)"
	}

	private var accessibilityText: String {
		var parts = [timeline.title, timeline.status.title]
		if let latest = timeline.latest {
			parts.append(latestText(latest))
			if let relative = latest.relativeText { parts.append(relative) }
		}
		return parts.joined(separator: ", ")
	}
}

/// A timeline's row: the system's icon, the update, and its newest build.
struct BetaTimelineRow: View {
	let timeline: BetaTimeline

	var body: some View {
		RouteLink(route: .betaTimeline(timeline.id)) {
			CatalogueRow(title: timeline.title, detail: detail) { side in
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

/// One update's page: what's expected of it, a few facts, then every build as a timeline, newest first.
struct BetaTimelineView: View {
	@Environment(\.catalogue) private var catalogue
	let timeline: BetaTimeline

	var body: some View {
		let system = catalogue.system(timeline.systemID)
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 30) {
				header

				let shownFacts = facts
				if !shownFacts.isEmpty {
					centred {
						LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 10)], spacing: 10) {
							ForEach(shownFacts) { fact in
								VStack(alignment: .leading, spacing: 2) {
									Text(fact.title)
										.font(.caption)
										.foregroundStyle(.secondary)
									Text(fact.value)
										.font(.headline)
										.minimumScaleFactor(0.8)
								}
								.frame(maxWidth: .infinity, alignment: .leading)
								.padding(12)
								.background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 16, style: .continuous))
								.accessibilityElement(children: .combine)
							}
						}
					}
				}

				if let expected = timeline.expected {
					titled("Expected") {
						Text(expected)
							.font(.title3)
							.fontDesign(.serif)
							.lineSpacing(3)
							.textSelection(.enabled)
					}
				}

				titled("Builds") {
					VStack(alignment: .leading, spacing: 0) {
						let builds = timeline.newestFirst
						ForEach(builds) { build in
							BetaBuildEntry(
								timeline: timeline,
								build: build,
								previous: previousBuild(before: build),
								isLast: build == builds.last
							)
						}
					}
				}

				if let system {
					titled("System") {
						RouteLink(route: .system(system.id)) {
							CatalogueRow(title: system.title) { side in
								SystemIcon(system: system, size: side)
							}
						}
					}
				}
			}
			.padding(.bottom, 20)
		}
		.detailHeaderScroll(isWhite: false)
		.returnsToTop(for: timeline.id)
		.shareLinkToolbar(.betaTimeline(timeline.id), title: timeline.title)
	}

	private var header: some View {
		DetailHeader(isWhite: false, title: timeline.title) {
			BetaTimelineIcon(timeline: timeline, size: 200)
		} subtitle: {
			VStack(spacing: 8) {
				BetaStatusBadge(status: timeline.status)
				if let latest = timeline.latest {
					Text(latest.isPredicted ? "\(latest.title) · Expected \(latest.dateText)" : "\(latest.title) · \(latest.dateText)")
						.foregroundStyle(.secondary)
				}
			}
		}
	}

	/// What can be worked out from the dates, and nothing more.
	private var facts: [BetaFact] {
		let real = timeline.comeOut
		guard let first = real.first else { return [] }
		var facts = [BetaFact]()
		facts.append(BetaFact(title: "Builds", value: "\(real.count)"))
		facts.append(BetaFact(title: "First build", value: first.dateText))
		if let release = real.last, release.stage == .release {
			facts.append(BetaFact(title: "Released", value: release.dateText))
			if let start = first.day, let end = release.day {
				facts.append(BetaFact(title: "In beta", value: dayCount(wholeDays(from: start, to: end))))
			}
		} else if let start = first.day {
			facts.append(BetaFact(title: "Under way", value: dayCount(wholeDays(from: start, to: .now))))
		}
		return facts
	}

	/// The build that came out just before this one, when this one has.
	private func previousBuild(before build: BetaTimeline.Build) -> BetaTimeline.Build? {
		guard !build.isPredicted, let index = timeline.builds.firstIndex(of: build), index > 0 else { return nil }
		return timeline.builds[index - 1]
	}

	private func centred(@ViewBuilder content: () -> some View) -> some View {
		content()
			.frame(maxWidth: 680, alignment: .leading)
			.padding(.horizontal, 20)
			.frame(maxWidth: .infinity)
	}

	private func titled(_ title: String, @ViewBuilder content: () -> some View) -> some View {
		centred {
			VStack(alignment: .leading, spacing: 12) {
				Text(title)
					.font(.title2.bold())
					.accessibilityAddTraits(.isHeader)
				content()
			}
		}
	}
}

private struct BetaFact: Identifiable {
	let title: String
	let value: String
	var id: String { title }
}

/// A dashed or solid line down the timeline's rail.
private struct RailLine: Shape {
	func path(in rect: CGRect) -> Path {
		var path = Path()
		path.move(to: CGPoint(x: rect.midX, y: rect.minY))
		path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
		return path
	}
}

/// One build on the timeline: its marker on the rail, then its date, number, interval and changes.
private struct BetaBuildEntry: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@ScaledMetric(relativeTo: .body) private var marker = 34
	@State private var showsAll = false
	let timeline: BetaTimeline
	let build: BetaTimeline.Build
	let previous: BetaTimeline.Build?
	let isLast: Bool

	/// Changes shown before the rest are folded away.
	private static let folded = 3

	var body: some View {
		HStack(alignment: .top, spacing: 14) {
			rail
			content
				.padding(.bottom, isLast ? 0 : 26)
		}
	}

	private var rail: some View {
		VStack(spacing: 0) {
			ZStack {
				if build.isPredicted {
					Circle()
						.strokeBorder(build.stageTint, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
					Image(systemName: build.stageSymbol)
						.foregroundStyle(build.stageTint)
				} else {
					Circle().fill(build.stageTint)
					Image(systemName: build.stageSymbol)
						.foregroundStyle(.white)
				}
			}
			.font(.system(size: marker * 0.42, weight: .semibold))
			.frame(width: marker, height: marker)
			.accessibilityHidden(true)

			if !isLast {
				RailLine()
					.stroke(.quaternary, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: build.isPredicted ? [1, 6] : []))
					.frame(width: marker)
					.frame(maxHeight: .infinity)
					.padding(.vertical, 4)
					.accessibilityHidden(true)
			}
		}
	}

	private var content: some View {
		VStack(alignment: .leading, spacing: 10) {
			VStack(alignment: .leading, spacing: 3) {
				Text(build.title)
					.font(.title3.bold())
					.accessibilityAddTraits(.isHeader)
				Text(build.stageName)
					.font(.subheadline)
					.foregroundStyle(build.stageTint)
				HStack(spacing: 6) {
					Text(build.isPredicted ? "Expected \(build.dateText)" : build.dateText)
					if let number = build.build {
						Text("·").foregroundStyle(.tertiary)
						Text(number).monospaced()
					}
				}
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.textSelection(.enabled)
				.contextMenu {
					if let source = timeline.source(for: build) {
						Link(destination: source.url) {
							Label("Open Source", systemImage: "safari")
						}
					}
				}
				if let interval {
					Text(interval)
						.font(.caption)
						.foregroundStyle(.tertiary)
				}
			}
			.accessibilityElement(children: .combine)

			if let expected = build.expected {
				Text(expected)
					.textSelection(.enabled)
			}

			changes

			if let note = build.note {
				Text(note)
					.font(.caption)
					.foregroundStyle(.secondary)
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}

	/// How long after the build before, when both have full dates.
	private var interval: String? {
		guard let previous, let start = previous.day, let end = build.day else { return nil }
		let days = wholeDays(from: start, to: end)
		return days == 0 ? "The same day as \(previous.title)" : "\(dayCount(days)) after \(previous.title)"
	}

	@ViewBuilder private var changes: some View {
		if let changes = build.changes, !changes.isEmpty {
			let shown = showsAll ? changes : Array(changes.prefix(Self.folded))
			VStack(alignment: .leading, spacing: 14) {
				ForEach(shown, id: \.self) { change in
					BetaChangeRow(change: change, deviceNames: deviceNames(change))
						.contextMenu {
							if let source = timeline.source(for: change) {
								Link(destination: source.url) {
									Label("Open Source", systemImage: "safari")
								}
							}
						}
				}
				if changes.count > Self.folded {
					Button {
						withAnimation(reduceMotion ? nil : .smooth) { showsAll.toggle() }
					} label: {
						Text(showsAll ? "Show Fewer" : "Show All \(changes.count) Changes")
							.font(.subheadline.weight(.medium))
					}
					.buttonStyle(.plain)
					.foregroundStyle(.tint)
				}
			}
		} else if !build.isPredicted {
			Text("No changes reported.")
				.foregroundStyle(.secondary)
		}
	}

	private func deviceNames(_ change: BetaTimeline.Change) -> String? {
		guard let ids = change.devices else { return nil }
		let names = ids.compactMap { catalogue.device($0)?.name }
		guard !names.isEmpty else { return nil }
		return "Only on \(names.formatted(.list(type: .and)))"
	}
}

/// One thing that changed: its symbol, the text, and the devices it's limited to.
private struct BetaChangeRow: View {
	let change: BetaTimeline.Change
	let deviceNames: String?

	var body: some View {
		HStack(alignment: .top, spacing: 12) {
			Image(systemName: change.symbol)
				.font(.title3)
				.foregroundStyle(.tint)
				.frame(width: 28)
				.accessibilityHidden(true)
			VStack(alignment: .leading, spacing: 3) {
				Text(change.text)
				if let deviceNames {
					Text(deviceNames)
						.font(.caption)
						.foregroundStyle(.secondary)
				}
			}
			Spacer(minLength: 0)
		}
		.contentShape(.rect)
		.accessibilityElement(children: .combine)
	}
}

#Preview("Beta timelines") {
	NavigationStack {
		BetasView()
	}
	.environment(Browser())
}
