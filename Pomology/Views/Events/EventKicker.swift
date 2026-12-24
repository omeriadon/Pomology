import SwiftUI

/// The small line above a title that says what kind of event it is.
struct EventKicker: View {
	let format: EventFormat?
	var isPredicted = false
	var isConfirmed = false
	var isLive = false
	var name: String?

	var body: some View {
		HStack(spacing: 5) {
			icon
			Text(words.joined(separator: " · ").uppercased())
				.font(.caption2.weight(.semibold))
				.tracking(0.8)
				.lineLimit(2)
		}
		.foregroundStyle(style)
	}

	private var style: AnyShapeStyle {
		if isLive { return AnyShapeStyle(.red) }
		if format == .release, !isPredicted, !isConfirmed { return AnyShapeStyle(.secondary) }
		return AnyShapeStyle(.tint)
	}

	private var words: [String] {
		let prefix: String? = if isLive {
			"Live Now"
		} else if isConfirmed {
			"Confirmed"
		} else {
			nil
		}
		return [prefix, format?.title ?? (prefix == nil ? "Event" : nil), name].compactMap(\.self)
	}

	@ViewBuilder private var icon: some View {
		if isLive {
			Circle()
				.fill(.red)
				.frame(width: 7, height: 7)
		} else if isConfirmed {
			Image(systemName: "calendar.badge.checkmark").imageScale(.small)
		} else if isPredicted {
			Image(systemName: "sparkles").imageScale(.small)
		} else if format == .release {
			Image(systemName: "newspaper").imageScale(.small)
		} else {
			Image(custom: AppTab.eventsSymbol)
		}
	}
}
