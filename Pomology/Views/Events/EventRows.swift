import SwiftUI

/// Sizes shared by the rows, so the month rail lines up all the way down.
private enum Rail {
	static let width: CGFloat = 56
	/// The room between the cards and the rail, where the arrows go.
	static let gutter: CGFloat = 38
	/// Where the line runs, from the rail's leading edge.
	static let line: CGFloat = 8
}

/// One row of the timeline: something on the left, and the calendar rail on the right.
/// Tapping the rail brings that month to the middle.
struct EventTimelineRow: View {
	let row: TimelineRow
	let jump: (String) -> Void

	private var hasEvents: Bool {
		if case .events = row.kind { true } else { false }
	}

	var body: some View {
		let base = EventTimelineRowContent(row: row)
			.frame(maxWidth: .infinity)
			.padding(.trailing, Rail.width + Rail.gutter)
			.overlay(alignment: .trailing) { EventTimelineRail(row: row, hasEvents: hasEvents, jump: jump) }
		if hasEvents {
			base.overlayPreferenceValue(CardAnchorKey.self) { cards in
				if !cards.isEmpty {
					EventTimelineArrows(cards: cards)
				}
			}
		} else {
			base
		}
	}
}

private struct EventTimelineRowContent: View {
	let row: TimelineRow

	var body: some View {
		switch row.kind {
			case .year:
				HStack(spacing: 14) {
					Text(String(row.month.year))
						.font(.system(.largeTitle, design: .serif, weight: .bold))
						.accessibilityAddTraits(.isHeader)
					Rectangle()
						.fill(LinearGradient(colors: [.secondary.opacity(0.5), .clear], startPoint: .leading, endPoint: .trailing))
						.frame(height: 1)
				}
				.padding(.top, 34)
				.padding(.bottom, 6)
			case let .events(events):
				VStack(spacing: 12) {
					ForEach(events) { event in
						RouteLink(route: .event(event.id)) {
							EventCard(event: event)
						}
						.anchorPreference(key: CardAnchorKey.self, value: .bounds) {
							[CardAnchor(bounds: $0, isPredicted: event.isPredicted)]
						}
					}
				}
				.padding(.vertical, 16)
			case .quiet:
				Color.clear.frame(height: 18)
			case .today:
				HStack(spacing: 8) {
					Label("Today · \(Date.now.formatted(.dateTime.day().month(.wide)))", systemImage: "location.fill")
						.font(.caption.bold())
						.foregroundStyle(.white)
						.padding(.horizontal, 12)
						.padding(.vertical, 7)
						.glassEffect(.regular.tint(Color.appAccent), in: .capsule)
					Rectangle()
						.fill(LinearGradient(colors: [.appAccent, .appAccent.opacity(0.4)], startPoint: .leading, endPoint: .trailing))
						.frame(height: 2)
						// Runs on across the gutter to the line.
						.padding(.trailing, -(Rail.gutter + Rail.line))
				}
				.padding(.vertical, 14)
				.accessibilityElement(children: .combine)
				.accessibilityAddTraits(.isHeader)
			case .noPredictions:
				VStack(spacing: 4) {
					Label("Nothing Expected Yet", systemImage: "sparkles")
						.font(.headline)
					Text("Events that are expected will appear up here.")
						.font(.footnote)
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.center)
				}
				.padding(20)
				.frame(maxWidth: .infinity)
				.overlay {
					RoundedRectangle(cornerRadius: 22, style: .continuous)
						.strokeBorder(.tertiary, style: StrokeStyle(lineWidth: 1, dash: [6, 5]))
				}
				.padding(.vertical, 14)
		}
	}
}

private struct EventTimelineRail: View {
	let row: TimelineRow
	let hasEvents: Bool
	let jump: (String) -> Void

	var body: some View {
		Button {
			jump(row.id)
		} label: {
			ZStack(alignment: .leading) {
				Rectangle()
					.fill(.quaternary)
					.frame(width: 2)
					.frame(maxHeight: .infinity)
					.padding(.leading, Rail.line - 1)
				switch row.kind {
					case let .events(events):
						let isLive = events.contains { $0.isLive() }
						node(size: isLive ? 12 : 11, style: isLive ? AnyShapeStyle(.red) : AnyShapeStyle(.tint))
						Text(isLive ? "LIVE" : (row.span?.shortName ?? row.month.shortName))
							.font(.subheadline.bold())
							.foregroundStyle(isLive ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
							.padding(.leading, Rail.line + 12)
					case .quiet:
						node(size: 4, style: AnyShapeStyle(.tertiary))
						Text(row.month.shortName)
							.font(.caption2)
							.foregroundStyle(.tertiary)
							.padding(.leading, Rail.line + 12)
					case .today:
						node(size: 14, style: AnyShapeStyle(.tint))
					case .year, .noPredictions:
						EmptyView()
				}
			}
			.frame(width: Rail.width, alignment: .leading)
			.frame(maxHeight: .infinity)
			.contentShape(.rect)
		}
		.buttonStyle(.plain)
		.accessibilityLabel(row.span?.title ?? row.month.title)
		.accessibilityHidden(!hasEvents)
	}

	private func node(size: CGFloat, style: AnyShapeStyle) -> some View {
		Circle()
			.fill(style)
			.frame(width: size, height: size)
			.padding(.leading, Rail.line - size / 2)
	}
}

/// An arrow from the middle of the month to each of its cards.
private struct EventTimelineArrows: View {
	let cards: [CardAnchor]

	var body: some View {
		GeometryReader { proxy in
			let start = CGPoint(x: proxy.size.width - Rail.width + Rail.line, y: proxy.size.height / 2)
			ForEach(cards.indices, id: \.self) { index in
				let card = proxy[cards[index].bounds]
				let end = CGPoint(x: card.maxX + 2, y: card.midY)
				// The curve stops short and a straight run carries on to the tip, so the stem never crosses the head.
				let join = CGPoint(x: end.x + 14, y: end.y)
				let middle = (start.x + join.x) / 2
				Path { path in
					path.move(to: start)
					path.addCurve(to: join, control1: CGPoint(x: middle, y: start.y), control2: CGPoint(x: middle, y: join.y))
					path.addLine(to: end)
				}
				.stroke(.tint, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: cards[index].isPredicted ? [4, 4] : []))
				Path { path in
					path.move(to: CGPoint(x: end.x + 6, y: end.y - 5))
					path.addLine(to: end)
					path.addLine(to: CGPoint(x: end.x + 6, y: end.y + 5))
				}
				.stroke(.tint, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
			}
		}
		.allowsHitTesting(false)
		.accessibilityHidden(true)
	}
}

private nonisolated struct CardAnchor {
	let bounds: Anchor<CGRect>
	let isPredicted: Bool
}

private nonisolated struct CardAnchorKey: PreferenceKey {
	static var defaultValue: [CardAnchor] { [] }

	static func reduce(value: inout [CardAnchor], nextValue: () -> [CardAnchor]) {
		value += nextValue()
	}
}
