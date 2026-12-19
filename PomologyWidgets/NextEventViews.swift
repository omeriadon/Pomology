import SwiftUI
import WidgetKit

// MARK: - Words

private extension EventMoment {
	/// The big number or phrase, and the small word that goes beside it.
	var headline: (big: String, unit: String?) {
		switch phase {
			case .live: ("Live Now", nil)
			case let .countdown(days): (String(days), days == 1 ? "day" : "days")
			case .today: ("Today", nil)
			case .justAnnounced: ("Just announced", nil)
			case let .expected(text): (text, nil)
		}
	}

	/// The headline as one phrase, for places that can't set it in two sizes.
	var sentence: String {
		switch phase {
			case .live: "Live Now"
			case let .countdown(days): "\(days) \(days == 1 ? "day" : "days")"
			case .today: "Today"
			case .justAnnounced: "Just announced"
			case let .expected(text): "Expected \(text)"
		}
	}

	/// The day, for an event that has one, such as "Wed 9 Sep".
	var shortDate: String? {
		event.date.isExact ? event.date.start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)) : nil
	}

	var longDate: String? {
		event.date.isExact ? event.date.start.formatted(.dateTime.weekday(.wide).day().month(.wide)) : nil
	}

	/// The quiet line under the headline.
	var quietLine: String {
		switch phase {
			case .live: "Live · \(event.title)"
			case .countdown: [shortDate, event.title].compactMap(\.self).joined(separator: " · ")
			case .today, .justAnnounced: event.title
			case .expected: "Expected · \(event.title)"
		}
	}

	/// A colour for the event, the same every time, so each event looks like itself.
	var hue: Double {
		var hash: UInt64 = 5381
		for byte in event.id.utf8 { hash = (hash &* 33) &+ UInt64(byte) }
		return Double(hash % 360) / 360
	}

	/// How close an event with a day is, from 0 far away to 1 here.
	var progress: Double {
		guard case let .countdown(days) = phase else {
			if case .expected = phase { return 0 }
			return 1
		}
		return 1 - Double(min(days, EventSchedule.gaugeDays)) / Double(EventSchedule.gaugeDays)
	}
}

// MARK: - Entry

struct NextEventView: View {
	@Environment(\.widgetFamily) private var family
	@Environment(\.isLuminanceReduced) private var isLuminanceReduced
	let entry: NextEventEntry

	var body: some View {
		if let moment = entry.moment {
			switch family {
				case .systemSmall:
					// StandBy at night drops the background and wants big, plain numbers.
					if isLuminanceReduced {
						BigCountdown(moment: moment)
					} else {
						SmallEvent(moment: moment, art: entry.art)
					}
				case .systemMedium:
					MediumEvent(moment: moment, now: entry.date, art: entry.art, photos: entry.photos)
				#if os(iOS)
					case .accessoryCircular:
						CircularEvent(moment: moment)
					case .accessoryRectangular:
						RectangularEvent(moment: moment)
					case .accessoryInline:
						InlineEvent(moment: moment)
				#endif
				default:
					BigCountdown(moment: moment)
			}
		} else {
			NoEvent()
		}
	}
}

// MARK: - Home Screen

/// The invite art fills the widget. An event with none gets a gradient and its symbol.
private struct EventArt: View {
	let moment: EventMoment
	let art: Image?

	var body: some View {
		if let art {
			art.widgetPhoto().scaledToFill()
		} else {
			ZStack {
				LinearGradient(
					colors: [
						Color(hue: moment.hue, saturation: 0.55, brightness: 0.75),
						Color(hue: (moment.hue + 0.12).truncatingRemainder(dividingBy: 1), saturation: 0.7, brightness: 0.3),
					],
					startPoint: .topLeading,
					endPoint: .bottomTrailing
				)
				Image(systemName: moment.event.symbol)
					.widgetAccentedRenderingMode(.fullColor)
					.font(.system(size: 64, weight: .semibold))
					.foregroundStyle(.white.opacity(0.28))
					.offset(y: -14)
			}
		}
	}
}

private struct SmallEvent: View {
	let moment: EventMoment
	let art: Image?

	var body: some View {
		let headline = moment.headline
		ZStack(alignment: .bottomLeading) {
			GeometryReader { proxy in
				EventArt(moment: moment, art: art)
					.frame(width: proxy.size.width, height: proxy.size.height)
					.clipped()
			}
			// A soft scrim, so the number reads over any art.
			LinearGradient(
				stops: [
					.init(color: .clear, location: 0.35),
					.init(color: .black.opacity(0.7), location: 1),
				],
				startPoint: .top,
				endPoint: .bottom
			)
			VStack(alignment: .leading, spacing: 1) {
				HStack(alignment: .firstTextBaseline, spacing: 4) {
					Text(headline.big)
						.font(.system(size: headline.unit == nil ? 30 : 46, weight: .heavy, design: .rounded))
						.contentTransition(.numericText())
					if let unit = headline.unit {
						Text(unit)
							.font(.system(size: 17, weight: .semibold, design: .rounded))
							.opacity(0.85)
					}
				}
				.lineLimit(1)
				.minimumScaleFactor(0.5)
				.widgetAccentable()
				Text(moment.quietLine)
					.font(.system(size: 12, weight: .medium, design: .rounded))
					.opacity(0.75)
					.lineLimit(1)
			}
			.foregroundStyle(.white)
			.shadow(color: .black.opacity(0.35), radius: 3, y: 1)
			.padding(14)
		}
		.containerBackground(for: .widget) { Color.black }
	}
}

private struct MediumEvent: View {
	@Environment(\.colorScheme) private var colorScheme
	let moment: EventMoment
	let now: Date
	let art: Image?
	let photos: [ProductPhoto]

	var body: some View {
		let headline = moment.headline
		HStack(spacing: 0) {
			GeometryReader { proxy in
				EventArt(moment: moment, art: art)
					.frame(width: proxy.size.width, height: proxy.size.height)
					.clipped()
			}
			.frame(maxWidth: .infinity)
			.layoutPriority(0)

			VStack(alignment: .leading, spacing: 0) {
				Text(moment.event.title)
					.font(.system(size: 12, weight: .semibold, design: .rounded))
					.foregroundStyle(.secondary)
					.lineLimit(1)
				HStack(alignment: .firstTextBaseline, spacing: 3) {
					Text(headline.big)
						.font(.system(size: headline.unit == nil ? 24 : 34, weight: .heavy, design: .rounded))
						.contentTransition(.numericText())
					if let unit = headline.unit {
						Text(unit)
							.font(.system(size: 14, weight: .semibold, design: .rounded))
							.foregroundStyle(.secondary)
					}
				}
				.lineLimit(1)
				.minimumScaleFactor(0.5)
				.widgetAccentable()
				Text(moment.longDate ?? (moment.event.isUpcoming ? "Expected" : moment.event.date.expectedText(now: now)))
					.font(.system(size: 12, weight: .medium, design: .rounded))
					.foregroundStyle(.secondary)
					.lineLimit(1)
				Spacer(minLength: 6)
				if !photos.isEmpty {
					HStack(spacing: 8) {
						ForEach(photos) { photo in
							photo.image.widgetPhoto()
								.scaledToFit()
								.frame(maxWidth: 52, maxHeight: 46)
								.accessibilityLabel(moment.event.isUpcoming ? "Expected: \(photo.name)" : photo.name)
						}
					}
					.frame(maxWidth: .infinity, alignment: .leading)
				}
			}
			.frame(maxWidth: .infinity, alignment: .leading)
			.padding(14)
			.layoutPriority(1)
		}
		.containerBackground(for: .widget) {
			Color(hue: moment.hue, saturation: 0.18, brightness: colorScheme == .dark ? 0.16 : 0.97)
		}
	}
}

// MARK: - Big numbers on black (StandBy, and the large widget)

private struct BigCountdown: View {
	let moment: EventMoment

	var body: some View {
		let headline = moment.headline
		VStack(spacing: 0) {
			Spacer(minLength: 0)
			Text(headline.big)
				.font(.system(size: headline.unit == nil ? 72 : 150, weight: .heavy, design: .rounded))
				.lineLimit(1)
				.minimumScaleFactor(0.3)
				.contentTransition(.numericText())
				.widgetAccentable()
			if let unit = headline.unit {
				Text(unit)
					.font(.system(size: 28, weight: .semibold, design: .rounded))
					.opacity(0.7)
			}
			Spacer(minLength: 0)
			Text(moment.quietLine)
				.font(.system(size: 15, weight: .medium, design: .rounded))
				.opacity(0.6)
				.lineLimit(1)
				.minimumScaleFactor(0.7)
		}
		.foregroundStyle(.white)
		.padding(16)
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.containerBackground(for: .widget) { Color.black }
	}
}

private struct NoEvent: View {
	var body: some View {
		VStack(spacing: 6) {
			Image(systemName: "calendar")
				.font(.system(size: 28, weight: .semibold))
				.widgetAccentable()
			Text("No event expected")
				.font(.system(size: 14, weight: .semibold, design: .rounded))
				.foregroundStyle(.secondary)
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.containerBackground(.fill.tertiary, for: .widget)
	}
}

// MARK: - Lock Screen

#if os(iOS)
	private struct CircularEvent: View {
		let moment: EventMoment

		var body: some View {
			Gauge(value: moment.progress) {
				Text("Days")
			} currentValueLabel: {
				switch moment.phase {
					case .live:
						Image(systemName: "dot.radiowaves.left.and.right")
					case let .countdown(days):
						Text(days, format: .number)
							.font(.system(.title3, design: .rounded, weight: .bold))
					case .today:
						Image(systemName: "star.fill")
					case .justAnnounced:
						Image(systemName: "sparkles")
					case .expected:
						Image(systemName: "calendar")
				}
			}
			.gaugeStyle(.accessoryCircularCapacity)
			.containerBackground(for: .widget) { Color.clear }
		}
	}

	private struct RectangularEvent: View {
		let moment: EventMoment

		var body: some View {
			VStack(alignment: .leading, spacing: 1) {
				Text(moment.event.title)
					.font(.headline)
					.widgetAccentable()
					.lineLimit(1)
				Text(moment.sentence)
					.font(.system(.body, design: .rounded, weight: .semibold))
					.lineLimit(1)
				if let date = moment.longDate {
					Text(date)
						.font(.caption)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				} else if moment.event.isUpcoming {
					Text("Date not announced")
						.font(.caption)
						.foregroundStyle(.secondary)
				}
			}
			.frame(maxWidth: .infinity, alignment: .leading)
			.containerBackground(for: .widget) { Color.clear }
		}
	}

	private struct InlineEvent: View {
		let moment: EventMoment

		var body: some View {
			let when = moment.shortDate ?? moment.event.date.expectedText(now: .now)
			Text("\(moment.event.title) · \(when)")
				.containerBackground(for: .widget) { Color.clear }
		}
	}
#endif
