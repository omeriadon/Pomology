import SwiftUI
import WidgetKit

struct BetasEntry: TimelineEntry {
	let date: Date
	let statuses: [BetaStatus]
}

struct BetasProvider: AppIntentTimelineProvider {
	func placeholder(in _: Context) -> BetasEntry {
		BetasEntry(date: .now, statuses: [])
	}

	func snapshot(for configuration: BetasConfigurationIntent, in _: Context) async -> BetasEntry {
		Self.entry(at: .now, timelines: WidgetData.betaTimelines(), version: configuration.version)
	}

	func timeline(for configuration: BetasConfigurationIntent, in _: Context) async -> Timeline<BetasEntry> {
		let now = Date.now
		// "2 days ago" and the progress bars change by the day, so there's an entry for each midnight for a week.
		let timelines = WidgetData.betaTimelines()
		let entries = ([now] + EventSchedule.midnights(after: now, count: 7)).map { Self.entry(at: $0, timelines: timelines, version: configuration.version) }
		return Timeline(entries: entries, policy: .after(entries.last?.date ?? now.addingTimeInterval(86400)))
	}

	private static func entry(at date: Date, timelines: [BetaTimeline], version: String?) -> BetasEntry {
		BetasEntry(date: date, statuses: BetaSchedule.statuses(from: timelines, version: version))
	}
}

struct BetasWidget: Widget {
	static let kind = "BetasWidget"

	var body: some WidgetConfiguration {
		AppIntentConfiguration(kind: Self.kind, intent: BetasConfigurationIntent.self, provider: BetasProvider()) { entry in
			BetasView(entry: entry)
				.widgetURL(URL(string: "pomology://betas"))
		}
		.configurationDisplayName("Betas")
		.description("The newest beta of each system, and when the next is expected.")
		.supportedFamilies(Self.families)
	}

	private static var families: [WidgetFamily] {
		#if os(iOS)
			[.systemMedium, .systemLarge, .accessoryRectangular]
		#else
			[.systemMedium, .systemLarge]
		#endif
	}
}

// MARK: - Views

struct BetasView: View {
	@Environment(\.widgetFamily) private var family
	let entry: BetasEntry

	var body: some View {
		switch family {
			#if os(iOS)
				case .accessoryRectangular:
					NewestBeta(statuses: entry.statuses, now: entry.date)
			#endif
			case .systemLarge:
				// Eight rows are as many as fit, even drawn small.
				let shown = Set(BetaSchedule.prominent(entry.statuses, limit: 8).map(\.id))
				BetaRows(statuses: entry.statuses.filter { shown.contains($0.id) }, now: entry.date, large: true)
			default:
				// Medium has room for four systems.
				BetaRows(statuses: BetaSchedule.prominent(entry.statuses, limit: 4), now: entry.date, large: false)
		}
	}
}

private struct BetaRows: View {
	let statuses: [BetaStatus]
	let now: Date
	let large: Bool

	var body: some View {
		Group {
			if statuses.isEmpty {
				Text("No betas yet")
					.font(.system(size: 15, weight: .semibold, design: .rounded))
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity, maxHeight: .infinity)
			} else if large {
				// Full-size rows while they fit, then smaller and closer ones for more systems or a smaller widget.
				ViewThatFits(in: .vertical) {
					rows(large: true, spacing: 12)
					rows(large: true, spacing: 6)
					rows(large: false, spacing: 6)
					rows(large: false, spacing: 2)
				}
			} else {
				rows(large: false, spacing: 6)
			}
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
		.containerBackground(.fill.tertiary, for: .widget)
	}

	private func rows(large: Bool, spacing: CGFloat) -> some View {
		VStack(alignment: .leading, spacing: spacing) {
			ForEach(statuses) { status in
				BetaRow(status: status, now: now, large: large)
			}
		}
	}
}

private struct BetaRow: View {
	let status: BetaStatus
	let now: Date
	let large: Bool

	var body: some View {
		VStack(alignment: .leading, spacing: large ? 4 : 2) {
			HStack(alignment: .firstTextBaseline, spacing: 6) {
				Image(systemName: status.platform.symbol)
					.font(.system(size: large ? 14 : 11, weight: .semibold))
					.frame(width: large ? 20 : 16)
					.widgetAccentable()
				Text(status.summary(at: now))
					.font(.system(size: large ? 15 : 12, weight: .semibold, design: .rounded))
					.lineLimit(1)
					.minimumScaleFactor(0.7)
			}
			HStack(spacing: 8) {
				ProgressView(value: status.elapsed(at: now))
					.progressViewStyle(ThinBar())
				Text(status.nextText(at: now))
					.font(.system(size: large ? 12 : 10, weight: .medium, design: .rounded))
					.foregroundStyle(.secondary)
					.lineLimit(1)
					.fixedSize()
			}
			.padding(.leading, large ? 26 : 22)
		}
	}
}

/// A thin bar for time gone by, against the usual wait for the next beta.
private struct ThinBar: ProgressViewStyle {
	func makeBody(configuration: Configuration) -> some View {
		GeometryReader { proxy in
			ZStack(alignment: .leading) {
				Capsule().fill(.secondary.opacity(0.25))
				Capsule()
					.fill(.tint)
					.frame(width: proxy.size.width * (configuration.fractionCompleted ?? 0))
					.widgetAccentable()
			}
		}
		.frame(height: 3)
	}
}

#if os(iOS)
	private struct NewestBeta: View {
		let statuses: [BetaStatus]
		let now: Date

		var body: some View {
			Group {
				if let newest = BetaSchedule.prominent(statuses, limit: 1).first {
					VStack(alignment: .leading, spacing: 1) {
						Text(newest.summary(at: now))
							.font(.system(.headline, design: .rounded))
							.lineLimit(2)
							.widgetAccentable()
						Text(newest.nextText(at: now))
							.font(.caption)
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
				} else {
					Text("No betas yet")
				}
			}
			.frame(maxWidth: .infinity, alignment: .leading)
			.containerBackground(for: .widget) { Color.clear }
		}
	}
#endif
