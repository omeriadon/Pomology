import SwiftUI
import WidgetKit

struct BetasEntry: TimelineEntry {
	let date: Date
	let statuses: [BetaStatus]
}

struct BetasProvider: TimelineProvider {
	func placeholder(in _: Context) -> BetasEntry {
		BetasEntry(date: .now, statuses: [])
	}

	func getSnapshot(in _: Context, completion: @escaping (BetasEntry) -> Void) {
		completion(Self.entry(at: .now))
	}

	func getTimeline(in _: Context, completion: @escaping (Timeline<BetasEntry>) -> Void) {
		let now = Date.now
		// "2 days ago" and the progress bars change by the day, so there's an entry for each midnight for a week.
		let entries = ([now] + EventSchedule.midnights(after: now, count: 7)).map { Self.entry(at: $0) }
		completion(Timeline(entries: entries, policy: .after(entries.last?.date ?? now.addingTimeInterval(86400))))
	}

	private static func entry(at date: Date) -> BetasEntry {
		BetasEntry(date: date, statuses: BetaSchedule.statuses(from: WidgetData.betaTimelines()))
	}
}

struct BetasWidget: Widget {
	static let kind = "BetasWidget"

	var body: some WidgetConfiguration {
		StaticConfiguration(kind: Self.kind, provider: BetasProvider()) { entry in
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
				BetaRows(statuses: entry.statuses, now: entry.date, large: true)
			default:
				// Medium has room for the four systems that moved most recently.
				BetaRows(statuses: Array(entry.statuses.sorted { $0.latestDate > $1.latestDate }.prefix(4)), now: entry.date, large: false)
		}
	}
}

private struct BetaRows: View {
	let statuses: [BetaStatus]
	let now: Date
	let large: Bool

	var body: some View {
		VStack(alignment: .leading, spacing: large ? 12 : 6) {
			if statuses.isEmpty {
				Text("No betas yet")
					.font(.system(size: 15, weight: .semibold, design: .rounded))
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity, maxHeight: .infinity)
			}
			ForEach(statuses) { status in
				BetaRow(status: status, now: now, large: large)
			}
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
		.containerBackground(.fill.tertiary, for: .widget)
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
				if let newest = statuses.max(by: { $0.latestDate < $1.latestDate }) {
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
