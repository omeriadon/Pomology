import SwiftUI

extension Catalogue {
	/// An event's devices, in the order it lists them.
	func devices(at event: PastEvent) -> [Device] {
		event.devices.compactMap { device($0) }
	}

	func systems(at event: PastEvent) -> [OperatingSystem] {
		event.systems.compactMap { system($0) }
	}
}

/// The card for one event on the timeline. Keynotes are large, press releases are slim,
/// confirmed events show a countdown or live badge, and predictions are dashed outlines.
struct EventCard: View {
	let event: TimelineEvent

	var body: some View {
		switch event {
			case let .past(event):
				if event.format == .keynote {
					KeynoteCard(event: event)
				} else {
					ReleaseCard(event: event)
				}
			case let .confirmed(event):
				ConfirmedCard(event: event)
			case let .upcoming(event):
				PredictedCard(event: event)
		}
	}
}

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
		} else if isPredicted {
			"Predicted"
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
			Image(AppTab.eventsSymbol)
		}
	}
}

private struct KeynoteCard: View {
	@Environment(\.catalogue) private var catalogue
	let event: PastEvent

	var body: some View {
		let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
		VStack(alignment: .leading, spacing: 0) {
			art
			VStack(alignment: .leading, spacing: 8) {
				EventKicker(format: .keynote, name: event.name?.value.string)
				Text(event.title)
					.font(.title2.bold())
					.fontDesign(.serif)
					.fixedSize(horizontal: false, vertical: true)
				Text(event.summary)
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.lineLimit(3)
				HStack(spacing: 6) {
					Text(eventDayTitle(event.day))
						.font(.footnote.weight(.medium))
					if let counts = EventCounts.text(devices: event.devices.count, systems: event.systems.count) {
						Text("·").foregroundStyle(.tertiary)
						Text(counts)
							.font(.footnote)
							.foregroundStyle(.secondary)
					}
					Spacer(minLength: 0)
					Image(systemName: "chevron.right")
						.font(.footnote.weight(.semibold))
						.foregroundStyle(.tertiary)
						.accessibilityHidden(true)
				}
				.padding(.top, 2)
			}
			.multilineTextAlignment(.leading)
			.padding(16)
			.frame(maxWidth: .infinity, alignment: .leading)
		}
		.background {
			ZStack {
				Rectangle().fill(.regularMaterial)
				LinearGradient(colors: [.appAccent.opacity(0.14), .clear], startPoint: .top, endPoint: .bottom)
			}
		}
		.clipShape(shape)
		.overlay {
			shape.strokeBorder(
				LinearGradient(colors: [.appAccent.opacity(0.55), .primary.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing),
				lineWidth: 1
			)
		}
		.shadow(color: .black.opacity(0.08), radius: 12, y: 5)
		.contentShape(shape)
		.accessibilityElement(children: .combine)
	}

	/// The invitation, or failing that the devices announced, the systems, or the highlights' symbols.
	@ViewBuilder private var art: some View {
		let devices = catalogue.devices(at: event).withoutRepeatedVariants
		let systems = catalogue.systems(at: event)
		if let invite = event.invite {
			InviteArt(invite: invite)
		} else if !devices.isEmpty {
			HStack(spacing: 10) {
				ForEach(devices.prefix(4)) { device in
					DeviceArt(device: device)
						.frame(maxWidth: .infinity)
				}
			}
			.frame(height: 116)
			.padding(14)
			// Photos are made for white, as on device pages.
			.background(.white)
			.environment(\.colorScheme, .light)
		} else if !systems.isEmpty || !event.highlights.isEmpty {
			HStack(spacing: 14) {
				if systems.isEmpty {
					ForEach(event.highlights.prefix(5), id: \.self) { highlight in
						Image(systemName: highlight.symbol)
							.font(.title)
							.foregroundStyle(.tint)
					}
				} else {
					ForEach(systems.prefix(5)) { system in
						SystemIcon(system: system, size: 56)
					}
				}
			}
			.frame(maxWidth: .infinity)
			.frame(height: 92)
			.background(Color.appAccent.opacity(0.12))
		}
	}
}

/// The whole invitation at its own proportions, so none of it is cropped.
struct InviteArt: View {
	let invite: PastEvent.Invite

	var body: some View {
		CatalogueImage(invite.asset, quality: .large)
			.frame(maxWidth: .infinity)
			.accessibilityLabel("Apple's invitation")
	}
}

private struct ReleaseCard: View {
	@Environment(\.catalogue) private var catalogue
	let event: PastEvent

	var body: some View {
		let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
		HStack(spacing: 12) {
			if let device = catalogue.devices(at: event).first {
				DeviceArt(device: device)
					.frame(width: 52, height: 52)
					.padding(6)
					.background(.white, in: .rect(cornerRadius: 12, style: .continuous))
					.environment(\.colorScheme, .light)
			}
			VStack(alignment: .leading, spacing: 3) {
				EventKicker(format: .release, name: event.name?.value.string)
				Text(event.title)
					.font(.headline)
					.fontDesign(.serif)
				Text(eventDayTitle(event.day))
					.font(.caption)
					.foregroundStyle(.secondary)
			}
			.multilineTextAlignment(.leading)
			Spacer(minLength: 0)
			Image(systemName: "chevron.right")
				.font(.footnote.weight(.semibold))
				.foregroundStyle(.tertiary)
				.accessibilityHidden(true)
		}
		.padding(10)
		.background(.thinMaterial, in: shape)
		.overlay { shape.strokeBorder(.primary.opacity(0.06), lineWidth: 1) }
		.contentShape(shape)
		.accessibilityElement(children: .combine)
	}
}

/// "8 devices · 2 systems", from counts already in the data.
enum EventCounts {
	static func text(devices: Int, systems: Int) -> String? {
		var parts: [String] = []
		if devices > 0 { parts.append(devices == 1 ? "1 device" : "\(devices) devices") }
		if systems > 0 { parts.append(systems == 1 ? "1 system" : "\(systems) systems") }
		return parts.isEmpty ? nil : parts.joined(separator: " · ")
	}
}

private struct ConfirmedCard: View {
	let event: ConfirmedEvent

	var body: some View {
		TimelineView(.periodic(from: .now, by: 30)) { context in
			let phase = event.phase(at: context.date)
			let isLive = phase == .live
			let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
			VStack(alignment: .leading, spacing: 0) {
				if let invite = event.invite {
					InviteArt(invite: invite)
						.frame(maxWidth: .infinity)
						.aspectRatio(16 / 9, contentMode: .fill)
						.clipped()
				}
				VStack(alignment: .leading, spacing: 8) {
					HStack(spacing: 8) {
						EventKicker(
							format: event.format,
							isConfirmed: phase == .scheduled,
							isLive: isLive,
							name: event.name?.value.string
						)
						Spacer(minLength: 0)
						if isLive {
							Text("LIVE")
								.font(.caption2.weight(.bold))
								.foregroundStyle(.white)
								.padding(.horizontal, 8)
								.padding(.vertical, 3)
								.background(.red, in: .capsule)
						} else if phase == .ended {
							Text("ENDED")
								.font(.caption2.weight(.semibold))
								.foregroundStyle(.secondary)
								.padding(.horizontal, 8)
								.padding(.vertical, 3)
								.background(.quaternary, in: .capsule)
						}
					}
					Text(event.title)
						.font(.title2.bold())
						.fontDesign(.serif)
						.fixedSize(horizontal: false, vertical: true)
					if isLive, let headline = event.live?.headline ?? event.live?.status {
						Text(headline)
							.font(.subheadline.weight(.medium))
							.foregroundStyle(.primary)
							.lineLimit(2)
					} else {
						Text(event.summary)
							.font(.subheadline)
							.foregroundStyle(.secondary)
							.lineLimit(3)
					}
					HStack(spacing: 6) {
						if isLive {
							if let start = event.startDate {
								Text("Started \(start, style: .relative) ago")
									.font(.footnote.weight(.medium))
									.foregroundStyle(.red)
							} else {
								Text("Happening now")
									.font(.footnote.weight(.medium))
									.foregroundStyle(.red)
							}
						} else if let start = event.startDate {
							Text(start.formatted(date: .abbreviated, time: .shortened))
								.font(.footnote.weight(.medium))
							if phase == .scheduled {
								Text("·").foregroundStyle(.tertiary)
								Text(start, style: .relative)
									.font(.footnote)
									.foregroundStyle(.secondary)
							}
						} else {
							Text(eventDayTitle(event.day))
								.font(.footnote.weight(.medium))
						}
						Spacer(minLength: 0)
						Image(systemName: "chevron.right")
							.font(.footnote.weight(.semibold))
							.foregroundStyle(.tertiary)
							.accessibilityHidden(true)
					}
					.padding(.top, 2)
				}
				.multilineTextAlignment(.leading)
				.padding(18)
			}
			.frame(maxWidth: .infinity, alignment: .leading)
			.background {
				if isLive {
					shape.fill(
						LinearGradient(colors: [.red.opacity(0.14), .red.opacity(0.03)], startPoint: .topLeading, endPoint: .bottomTrailing)
					)
				} else {
					shape.fill(.thinMaterial)
				}
			}
			.clipShape(shape)
			.overlay {
				shape.strokeBorder(
					isLive ? Color.red.opacity(0.75) : Color.appAccent.opacity(0.55),
					lineWidth: isLive ? 1.75 : 1.25
				)
			}
			.contentShape(shape)
			.accessibilityElement(children: .combine)
		}
	}
}

private struct PredictedCard: View {
	let event: UpcomingEvent

	var body: some View {
		let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
		VStack(alignment: .leading, spacing: 6) {
			EventKicker(format: event.format, isPredicted: true)
			Text(event.title)
				.font(.title3.bold())
				.fontDesign(.serif)
				.fixedSize(horizontal: false, vertical: true)
			if let expected = event.expected {
				Text(expected.title)
					.font(.subheadline)
					.foregroundStyle(.secondary)
			}
			let categories = DeviceCategory.allCases.filter { category in
				event.products?.contains { $0.category == category.rawValue } == true
			}
			if !categories.isEmpty {
				HStack(spacing: 12) {
					ForEach(categories) { category in
						Image(systemName: category.symbol)
							.accessibilityLabel(category.title)
					}
					Spacer(minLength: 0)
					if let count = event.products?.count {
						Text(count == 1 ? "1 product" : "\(count) products")
							.font(.footnote)
					}
				}
				.font(.title3)
				.foregroundStyle(.tertiary)
				.padding(.top, 4)
			}
		}
		.multilineTextAlignment(.leading)
		.padding(16)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background {
			shape.fill(
				LinearGradient(colors: [.appAccent.opacity(0.10), .appAccent.opacity(0.02)], startPoint: .topLeading, endPoint: .bottomTrailing)
			)
		}
		.overlay {
			shape.strokeBorder(Color.appAccent.opacity(0.55), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
		}
		.contentShape(shape)
		.accessibilityElement(children: .combine)
	}
}

extension [Device] {
	/// One of each variant group, since sizes of one product look alike.
	var withoutRepeatedVariants: [Device] {
		var seen: Set<String> = []
		return filter { seen.insert($0.variantGroup?.id ?? $0.id).inserted }
	}
}
