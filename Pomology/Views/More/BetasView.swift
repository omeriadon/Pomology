import SwiftUI

/// Every beta timeline, a section per platform, newest update first.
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
				List {
					ForEach(BetaTimeline.Platform.allCases) { platform in
						let rows = timelines.filter { $0.platform == platform }
						if !rows.isEmpty {
							Section(platform.rawValue) {
								ForEach(rows) { timeline in
									BetaTimelineRow(timeline: timeline)
								}
							}
						}
					}
				}
				.listStyle(.inset)
			}
		}
		.scrollContentBackground(.hidden)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.toolbarTitleView("Beta Timelines")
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
		let name = latest.isPredicted ? "\(latest.title), expected" : latest.title
		return "\(name) · \(latest.dateText)"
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

/// One update's page: what's expected of it, then every build newest first, each with what changed since the one before.
struct BetaTimelineView: View {
	@Environment(\.catalogue) private var catalogue
	let timeline: BetaTimeline

	var body: some View {
		let system = catalogue.system(timeline.systemID)
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 30) {
				header(system: system)

				if let expected = timeline.expected {
					titled("Expected") {
						Text(expected)
							.font(.title3)
							.fontDesign(.serif)
							.lineSpacing(3)
							.textSelection(.enabled)
					}
				}

				ForEach(timeline.newestFirst) { build in
					titled(build.title) {
						BetaBuildDetails(timeline: timeline, build: build)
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
	}

	private func header(system: OperatingSystem?) -> some View {
		DetailHeader(isWhite: false, title: timeline.title) {
			BetaTimelineIcon(timeline: timeline, size: 200)
		} subtitle: {
			if let latest = timeline.latest {
				Text(latest.isPredicted ? "\(latest.title) expected \(latest.dateText)" : "\(latest.title) · \(latest.dateText)")
					.foregroundStyle(.secondary)
			}
		}
	}

	private func titled(_ title: String, @ViewBuilder content: () -> some View) -> some View {
		VStack(alignment: .leading, spacing: 10) {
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

/// A build's date and number, then what changed, or for a prediction what's expected.
private struct BetaBuildDetails: View {
	@Environment(\.catalogue) private var catalogue
	let timeline: BetaTimeline
	let build: BetaTimeline.Build

	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			facts

			if let expected = build.expected {
				Text(expected)
					.textSelection(.enabled)
			}

			if let changes = build.changes, !changes.isEmpty {
				VStack(alignment: .leading, spacing: 14) {
					ForEach(changes, id: \.self) { change in
						BetaChangeRow(change: change, deviceNames: deviceNames(change))
							.contextMenu {
								if let source = timeline.source(for: change) {
									Link(destination: source.url) {
										Label("Open Source", systemImage: "safari")
									}
								}
							}
					}
				}
			} else if !build.isPredicted {
				Text("No changes reported.")
					.foregroundStyle(.secondary)
			}

			if let note = build.note {
				Text(note)
					.font(.caption)
					.foregroundStyle(.secondary)
			}
		}
	}

	private var facts: some View {
		VStack(spacing: 0) {
			fact("Date", build.isPredicted ? "Expected \(build.dateText)" : build.dateText)
				.contextMenu {
					if let source = timeline.source(for: build) {
						Link(destination: source.url) {
							Label("Open Source", systemImage: "safari")
						}
					}
				}
			if let number = build.build {
				Divider()
				fact("Build", number, monospaced: true)
			}
		}
	}

	private func fact(_ title: String, _ value: String, monospaced: Bool = false) -> some View {
		HStack {
			Text(title)
				.foregroundStyle(.secondary)
			Spacer()
			Text(value)
				.monospaced(monospaced)
				.multilineTextAlignment(.trailing)
				.textSelection(.enabled)
		}
		.padding(.vertical, 10)
		.accessibilityElement(children: .combine)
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
		HStack(alignment: .top, spacing: 14) {
			Image(systemName: change.symbol)
				.font(.title2)
				.foregroundStyle(.tint)
				.frame(width: 36)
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

#if os(macOS)
	/// "Beta Timelines" in the app menu, which opens their window.
	struct BetasCommand: View {
		@Environment(\.openWindow) private var openWindow

		var body: some View {
			Button("Beta Timelines", systemImage: AppTab.betasSymbol) {
				openWindow(id: "betas")
			}
			.accessibilityLabel("Open Beta Timelines")
		}
	}
#endif

#Preview("Beta timelines") {
	NavigationStack {
		BetasView()
	}
	.environment(Browser())
}
