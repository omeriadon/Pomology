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
			.safeAreaBar(edge: .top) { bar(rows: rows, page: page) }
			.scrollEdgeEffectStyle(.soft, for: .all)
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
		.toolbarTitleView("Events")
	}

	/// Today, a chip for each year, and the calendar.
	private func bar(rows: [TimelineRow], page: ScrollViewProxy) -> some View {
		let years = rows.filter { $0.kind == .year }.map(\.month.year)
		let shownYear = rows.first { $0.id == visibleRow }?.month.year
		return GlassEffectContainer(spacing: 8) {
			HStack(spacing: 8) {
				Button("Today") { scroll(page, to: TimelineRow.todayID, anchor: .center) }
					.buttonStyle(.glassProminent)
				ScrollViewReader { chips in
					ScrollView(.horizontal) {
						HStack(spacing: 6) {
							ForEach(years, id: \.self) { year in
								Button {
									scroll(page, to: "year-\(year)", anchor: .top)
								} label: {
									Text(String(year))
										.fontWeight(year == shownYear ? .bold : .regular)
										.foregroundStyle(year == shownYear ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
								}
								.buttonStyle(.glass)
								.accessibilityAddTraits(year == shownYear ? .isSelected : [])
								.id(year)
							}
						}
						.padding(.vertical, 2)
					}
					.scrollIndicators(.hidden)
					.onChange(of: shownYear) { _, year in
						guard let year else { return }
						withAnimation(reduceMotion ? nil : .snappy) { chips.scrollTo(year, anchor: .center) }
					}
				}
				Button("Calendar", systemImage: "calendar") { showsCalendar = true }
					.labelStyle(.iconOnly)
					.buttonStyle(.glass)
					.popover(isPresented: $showsCalendar) {
						EventCalendar(rows: rows) { id in
							scroll(page, to: id, anchor: .center)
						}
						.presentationCompactAdaptation(.popover)
					}
			}
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 6)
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
