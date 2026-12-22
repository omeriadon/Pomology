import SwiftUI

/// Apple's events on one timeline: predictions above today, what has happened below it.
struct EventsView: View {
	@Environment(\.catalogue) private var catalogue
	/// Stands in for the catalogue's predictions in previews.
	var sampleUpcoming: [UpcomingEvent]?
	/// Stands in for the catalogue's confirmed/live events in previews.
	var sampleConfirmed: [ConfirmedEvent]?

	var body: some View {
		let rows = TimelineRow.rows(
			past: catalogue.events,
			confirmed: sampleConfirmed ?? catalogue.confirmedEvents,
			upcoming: sampleUpcoming ?? catalogue.upcomingEvents,
			today: .current
		)
		EventsTimelineScroll(rows: rows)
			.scrollEdgeEffectStyle(.automatic, for: .top)
			.scrollEdgeEffectStyle(.soft, for: .bottom)
			.requiresCatalogue(["events"], title: "Apple Events")
	}
}

/// Keeps scroll-position tracking separate from `EventsView` so scrolling past a month row never rebuilds `TimelineRow.rows`.
private struct EventsTimelineScroll: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(Browser.self) private var browser
	let rows: [TimelineRow]
	@State private var hasPositioned = false
	@State private var showsCalendar = false

	var body: some View {
		ScrollViewReader { page in
			ScrollView {
				LazyVStack(spacing: 0) {
					ForEach(rows) { row in
						EventTimelineRow(row: row) { id in
							scroll(page, to: id, anchor: .center)
						}
						.id(row.id)
					}
				}
				.scrollTargetLayout()
				.frame(maxWidth: 680)
				.padding(.leading, 16)
				.padding(.trailing, 8)
				.padding(.bottom, 30)
				.frame(maxWidth: .infinity)
			}
			.modifier(RemembersTimelineRow())
			.toolbar {
				ToolbarItem(placement: .primaryAction) { calendarButton(page: page) }
			}
			.task {
				guard !hasPositioned else { return }
				hasPositioned = true
				// The rows have to be laid out before there's anywhere to scroll to.
				await Task.yield()
				if let last = browser.timelineRow, rows.contains(where: { $0.id == last }) {
					page.scrollTo(last, anchor: .top)
				} else {
					page.scrollTo(TimelineRow.todayID, anchor: .center)
				}
			}
		}
	}

	/// The calendar, for jumping to any month.
	private func calendarButton(page: ScrollViewProxy) -> some View {
		Button("Calendar", systemImage: "calendar") { showsCalendar = true }
			.popover(isPresented: $showsCalendar) {
				EventCalendar(rows: rows) { id in
					scroll(page, to: id, anchor: .center)
				}
				.presentationCompactAdaptation(.popover)
			}
	}

	private func scroll(_ page: ScrollViewProxy, to id: String, anchor: UnitPoint) {
		withAnimation(reduceMotion ? nil : .snappy) {
			page.scrollTo(id, anchor: anchor)
		}
	}
}

/// Notes the row at the top. It holds that state itself, so passing a month rebuilds none of the rows.
private struct RemembersTimelineRow: ViewModifier {
	@Environment(Browser.self) private var browser
	@State private var visibleRow: String?

	func body(content: Content) -> some View {
		content
			.scrollPosition(id: $visibleRow, anchor: .top)
			.onChange(of: visibleRow) { _, row in
				if let row { browser.timelineRow = row }
			}
	}
}

extension UpcomingEvent {
	/// Made-up predictions, only for previews. Real ones are written by hand in `Data/Events/Upcoming`.
	static var samples: [UpcomingEvent] {
		let next = EventMonth(index: EventMonth.current.index + 3)
		let later = EventMonth(index: EventMonth.current.index + 9)
		func text(_ month: EventMonth) -> String {
			"\(month.year)-\(month.month < 10 ? "0" : "")\(month.month)"
		}
		return [
			UpcomingEvent(
				id: "upcoming-\(text(next))",
				title: "Sample spring releases",
				date: text(next),
				format: .release,
				summary: "Sample text for previews.",
				products: [Product(name: "Sample iPad", category: "ipad", replaces: nil, note: nil)],
				highlights: nil
			),
			UpcomingEvent(
				id: "upcoming-\(text(later))",
				title: "Sample iPhone keynote",
				date: text(later),
				format: .keynote,
				summary: "Sample text for previews.",
				products: [
					Product(name: "Sample iPhone", category: "iphone", replaces: Catalogue.bundled.devices(in: .iphone).first?.id, note: "A sample note."),
					Product(name: "Sample Watch", category: "watch", replaces: nil, note: nil),
				],
				highlights: [Highlight(title: "Sample highlight", description: "Something expected.", symbol: "sparkles")]
			),
		]
	}
}

extension ConfirmedEvent {
	/// Made-up confirmed and live events, only for previews. Real ones live in `Data/Events/Confirmed`.
	static var samples: [ConfirmedEvent] {
		let formatter = ISO8601DateFormatter()
		let dayFormatter = DateFormatter()
		dayFormatter.calendar = Calendar(identifier: .gregorian)
		dayFormatter.timeZone = .gmt
		dayFormatter.dateFormat = "yyyy-MM-dd"
		let source = Source(title: "Apple Events", publisher: "Apple", url: URL(string: "https://www.apple.com/au/apple-events/")!, checked: "2026-12-19")
		return [
			liveSample(iso: formatter, day: dayFormatter, source: source),
			confirmedSample(iso: formatter, day: dayFormatter, source: source),
		]
	}

	private static func liveSample(iso: ISO8601DateFormatter, day: DateFormatter, source: Source) -> ConfirmedEvent {
		let start = Date.now.addingTimeInterval(-18 * 60)
		let end = Date.now.addingTimeInterval(102 * 60)
		let dayText = day.string(from: start)
		let announcements: [Announcement] = [
			Announcement(time: iso.string(from: start.addingTimeInterval(5 * 60)), title: "Apple Watch update", detail: "Faster S-series chip and brighter display.", symbol: "applewatch"),
			Announcement(time: iso.string(from: start.addingTimeInterval(15 * 60)), title: "New iPhone previewed", detail: "Redesigned camera system and new silicon.", symbol: "iphone"),
		]
		let liveState = LiveState(
			isLive: true,
			status: "Tim Cook on stage",
			headline: "Introducing the next generation of iPhone",
			announcements: announcements
		)
		let product = UpcomingEvent.Product(name: "Sample iPhone Pro", category: "iphone", replaces: Catalogue.bundled.devices(in: .iphone).first?.id, note: nil)
		return ConfirmedEvent(
			id: "confirmed-\(dayText)-live",
			title: "Sample Live Keynote",
			name: Spec(value: .string("Glowtime"), evidence: [Evidence(source: "apple", quote: "Glowtime")]),
			format: .keynote,
			date: Spec(value: .string(dayText), evidence: [Evidence(source: "apple", quote: "Today")]),
			startsAt: iso.string(from: start),
			endsAt: iso.string(from: end),
			location: "Apple Park, Cupertino",
			summary: "Apple's live keynote presentation, currently underway.",
			invite: nil,
			icon: nil,
			watch: PastEvent.WatchLinks(youtube: nil, appleTV: URL(string: "https://tv.apple.com/"), podcasts: nil),
			products: [product],
			highlights: nil,
			live: liveState,
			sources: ["apple": source]
		)
	}

	private static func confirmedSample(iso: ISO8601DateFormatter, day: DateFormatter, source: Source) -> ConfirmedEvent {
		let start = Date.now.addingTimeInterval(6 * 86400)
		let end = start.addingTimeInterval(7200)
		let dayText = day.string(from: start)
		let product = UpcomingEvent.Product(name: "Sample Mac", category: "mac", replaces: nil, note: "Expected on stage.")
		let highlight = UpcomingEvent.Highlight(title: "Next major OS releases", description: "First look at upcoming software.", symbol: "sparkles")
		return ConfirmedEvent(
			id: "confirmed-\(dayText)",
			title: "Sample Confirmed Event",
			name: Spec(value: .string("WWDC"), evidence: [Evidence(source: "apple", quote: "WWDC")]),
			format: .keynote,
			date: Spec(value: .string(dayText), evidence: [Evidence(source: "apple", quote: "Confirmed date")]),
			startsAt: iso.string(from: start),
			endsAt: iso.string(from: end),
			location: "Apple Park, Cupertino",
			summary: "Apple's officially confirmed keynote with a live countdown.",
			invite: nil,
			icon: nil,
			watch: PastEvent.WatchLinks(youtube: nil, appleTV: URL(string: "https://tv.apple.com/"), podcasts: nil),
			products: [product],
			highlights: [highlight],
			live: nil,
			sources: ["apple": source]
		)
	}
}

#Preview("Timeline with live & confirmed") {
	NavigationStack {
		EventsView(sampleUpcoming: UpcomingEvent.samples, sampleConfirmed: ConfirmedEvent.samples)
	}
	.environment(Browser())
}

#Preview("Timeline with sample predictions") {
	NavigationStack {
		EventsView(sampleUpcoming: UpcomingEvent.samples)
	}
	.environment(Browser())
}

#Preview("Timeline") {
	NavigationStack {
		EventsView()
	}
	.environment(Browser())
}
