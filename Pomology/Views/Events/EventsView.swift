import SwiftUI

/// Apple's events on one timeline: predictions above today, what has happened below it.
struct EventsView: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@State private var visibleRow: String?
	@State private var hasPositioned = false
	@State private var showsCalendar = false
	/// Stands in for the catalogue's predictions in previews.
	var sampleUpcoming: [UpcomingEvent]?

	var body: some View {
		let rows = TimelineRow.rows(past: catalogue.events, upcoming: sampleUpcoming ?? catalogue.upcomingEvents, today: .current)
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
			.scrollPosition(id: $visibleRow, anchor: .top)
			.toolbar {
				ToolbarItem(placement: .primaryAction) { calendarButton(rows: rows, page: page) }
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
			.onChange(of: visibleRow) { _, row in
				if let row { browser.timelineRow = row }
			}
		}
		.scrollEdgeEffectStyle(.automatic, for: .top)
		.scrollEdgeEffectStyle(.soft, for: .bottom)
	}

	/// The calendar, for jumping to any month.
	private func calendarButton(rows: [TimelineRow], page: ScrollViewProxy) -> some View {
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

#if os(macOS)
	/// "Events" in the app menu, which opens the timeline's window.
	struct EventsCommand: View {
		@Environment(\.openWindow) private var openWindow

		var body: some View {
			Button("Events") { openWindow(id: "events") }
				.keyboardShortcut("e", modifiers: [.command, .shift])
		}
	}
#endif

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
				month: text(next),
				format: .release,
				summary: "Sample text for previews.",
				products: [Product(name: "Sample iPad", category: "ipad", replaces: nil, note: nil)],
				highlights: nil
			),
			UpcomingEvent(
				id: "upcoming-\(text(later))",
				title: "Sample iPhone keynote",
				month: text(later),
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
