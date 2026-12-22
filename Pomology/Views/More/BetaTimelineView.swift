import SwiftUI

/// One update's page: what's expected of it, a few facts, then every build as a timeline, newest first.
struct BetaTimelineView: View {
	@Environment(\.catalogue) private var catalogue
	let timeline: BetaTimeline

	var body: some View {
		let system = catalogue.system(timeline.systemID)
		let shownFacts = facts
		let builds = timeline.newestFirst
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 30) {
				BetaTimelineHeader(timeline: timeline)

				if !shownFacts.isEmpty {
					BetaFactsGrid(facts: shownFacts)
						.frame(maxWidth: 680, alignment: .leading)
						.padding(.horizontal, 20)
						.frame(maxWidth: .infinity)
				}

				if let expected = timeline.expected {
					BetaTimelineSection(title: "Expected") {
						Text(expected)
							.font(.title3)
							.fontDesign(.serif)
							.lineSpacing(3)
							.textSelection(.enabled)
					}
				}

				BetaTimelineSection(title: "Builds") {
					LazyVStack(alignment: .leading, spacing: 0) {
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
					BetaTimelineSection(title: "System") {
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

	/// What can be worked out from the dates, and nothing more.
	private var facts: [BetaFact] {
		let real = timeline.comeOut
		guard let first = real.first else { return [] }
		var facts = [BetaFact]()
		facts.append(BetaFact(title: "Builds", value: "\(real.count)"))
		facts.append(BetaFact(title: "First build", value: first.dateText))
		// Point releases follow the first release, so they don't count as time in beta.
		if let release = real.first(where: { $0.stage == .release }) {
			facts.append(BetaFact(title: "Released", value: release.dateText))
			if first.stage != .release, let start = first.day, let end = release.day {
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
}

private struct BetaTimelineHeader: View {
	let timeline: BetaTimeline

	var body: some View {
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
}

private struct BetaFactsGrid: View {
	let facts: [BetaFact]

	var body: some View {
		LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 10)], spacing: 10) {
			ForEach(facts) { fact in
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

private struct BetaTimelineSection<Content: View>: View {
	let title: String
	@ViewBuilder let content: () -> Content

	var body: some View {
		VStack(alignment: .leading, spacing: 12) {
			Text(title)
				.font(.title2.bold())
				.accessibilityAddTraits(.isHeader)
			content()
		}
		.frame(maxWidth: 680, alignment: .leading)
		.padding(.horizontal, 20)
		.frame(maxWidth: .infinity)
	}
}

private struct BetaFact: Identifiable {
	let title: String
	let value: String
	var id: String { title }
}

/// Whole days from one date to another.
private func wholeDays(from start: Date, to end: Date) -> Int {
	Calendar(identifier: .gregorian).dateComponents([.day], from: start, to: end).day ?? 0
}

private func dayCount(_ days: Int) -> String {
	days == 1 ? "1 day" : "\(days) days"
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
	let timeline: BetaTimeline
	let build: BetaTimeline.Build
	let previous: BetaTimeline.Build?
	let isLast: Bool

	var body: some View {
		HStack(alignment: .top, spacing: 14) {
			BetaBuildRail(build: build, isLast: isLast)
			VStack(alignment: .leading, spacing: 10) {
				BetaBuildHeader(timeline: timeline, build: build, previous: previous)

				if let expected = build.expected {
					Text(expected)
						.textSelection(.enabled)
				}

				BetaBuildChanges(timeline: timeline, build: build)

				if let note = build.note {
					Text(note)
						.font(.caption)
						.foregroundStyle(.secondary)
				}
			}
			.frame(maxWidth: .infinity, alignment: .leading)
			.padding(.bottom, isLast ? 0 : 26)
		}
	}
}

private struct BetaBuildRail: View {
	@ScaledMetric(relativeTo: .body) private var marker = 34
	let build: BetaTimeline.Build
	let isLast: Bool

	var body: some View {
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
}

private struct BetaBuildHeader: View {
	let timeline: BetaTimeline
	let build: BetaTimeline.Build
	let previous: BetaTimeline.Build?

	var body: some View {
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
	}

	/// How long after the build before, when both have full dates.
	private var interval: String? {
		guard let previous, let start = previous.day, let end = build.day else { return nil }
		let days = wholeDays(from: start, to: end)
		return days == 0 ? "The same day as \(previous.title)" : "\(dayCount(days)) after \(previous.title)"
	}
}

private struct BetaBuildChanges: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@State private var showsAll = false
	let timeline: BetaTimeline
	let build: BetaTimeline.Build

	/// Changes shown before the rest are folded away.
	private static let folded = 3

	var body: some View {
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
