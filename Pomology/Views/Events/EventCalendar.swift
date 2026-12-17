import SwiftUI

/// Every year and month at a glance, with a mark on each month that has an event. Tapping one goes there.
struct EventCalendar: View {
	@Environment(\.dismiss) private var dismiss
	let rows: [TimelineRow]
	let pick: (String) -> Void

	private struct Entry {
		let row: String
		let events: [TimelineEvent]
	}

	var body: some View {
		let marked = markedMonths
		let years = rows.filter { $0.kind == .year }.map(\.month.year)
		let today = EventMonth.current
		ScrollView {
			Grid(horizontalSpacing: 2, verticalSpacing: 4) {
				GridRow {
					Color.clear
						.gridCellUnsizedAxes([.horizontal, .vertical])
					ForEach(1 ... 12, id: \.self) { month in
						Text(EventMonth(year: 2001, month: month).initial)
							.font(.caption2)
							.foregroundStyle(.secondary)
					}
				}
				ForEach(years, id: \.self) { year in
					GridRow {
						Text(String(year))
							.font(.caption.bold())
							.padding(.trailing, 6)
						ForEach(1 ... 12, id: \.self) { number in
							let month = EventMonth(year: year, month: number)
							cell(for: month, entry: marked[month], isToday: month == today)
						}
					}
				}
			}
			.padding(16)
		}
		.frame(idealWidth: 344, idealHeight: 420)
	}

	/// What each month with events holds, and the first of its rows.
	private var markedMonths: [EventMonth: Entry] {
		rows.reduce(into: [:]) { result, row in
			guard case let .events(events) = row.kind else { return }
			let earlier = result[row.month]
			result[row.month] = Entry(row: earlier?.row ?? row.id, events: (earlier?.events ?? []) + events)
		}
	}

	private func cell(for month: EventMonth, entry: Entry?, isToday: Bool) -> some View {
		Button {
			guard let entry else { return }
			dismiss()
			pick(entry.row)
		} label: {
			mark(for: entry?.events ?? [])
				.frame(width: 21, height: 28)
				.overlay {
					if isToday {
						RoundedRectangle(cornerRadius: 6).strokeBorder(.tint, lineWidth: 1)
					}
				}
				.contentShape(.rect)
		}
		.buttonStyle(.plain)
		.disabled(entry == nil)
		.accessibilityLabel("\(month.title), \(entry?.events.count ?? 0) events")
		.accessibilityHidden(entry == nil)
	}

	/// Filled for a keynote, a ring for press releases, and dashed when it's only predicted.
	@ViewBuilder private func mark(for events: [TimelineEvent]) -> some View {
		if events.isEmpty {
			Circle()
				.fill(.quaternary)
				.frame(width: 3, height: 3)
		} else if events.allSatisfy(\.isPredicted) {
			Circle()
				.strokeBorder(.tint, style: StrokeStyle(lineWidth: 1.5, dash: [2.5, 2]))
				.frame(width: 13, height: 13)
		} else if events.contains(where: { !$0.isPredicted && $0.format == .keynote }) {
			Circle()
				.fill(.tint)
				.frame(width: 13, height: 13)
		} else {
			Circle()
				.strokeBorder(.tint, lineWidth: 2)
				.frame(width: 11, height: 11)
		}
	}
}
