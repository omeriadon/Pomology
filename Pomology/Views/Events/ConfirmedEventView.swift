import SwiftUI

/// The page for an officially confirmed upcoming or currently live event.
struct ConfirmedEventView: View {
	let event: ConfirmedEvent

	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 30) {
				ConfirmedEventHeader(event: event)

				EventSection {
					Text(event.summary)
						.font(.title3)
						.lineSpacing(4)
				}

				if let live = event.live {
					ConfirmedEventLiveSection(event: event, live: live)
				}

				if let products = event.products, !products.isEmpty {
					EventSection(title: "Expected Products", detail: "\(products.count)") {
						VStack(spacing: 14) {
							ForEach(products, id: \.self) { product in
								ConfirmedProductCard(product: product)
							}
						}
					}
				}

				if let highlights = event.highlights, !highlights.isEmpty {
					EventSection(title: "Expected Highlights") {
						VStack(alignment: .leading, spacing: 18) {
							ForEach(highlights, id: \.self) { highlight in
								EventHighlight(symbol: highlight.symbol ?? "sparkles", title: highlight.title, detail: highlight.description)
							}
						}
					}
				}

				if !event.sources.isEmpty {
					ConfirmedEventSourcesSection(sources: event.sources)
				}
			}
			.padding(.bottom, 20)
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
		.toolbarTitleDisplayMode(.inline)
		.returnsToTop(for: event.id)
		.shareCardToolbar(.event(event.id), title: event.title, artwork: ShareCardArtwork(asset: event.icon?.asset)) {
			ConfirmedEventShareCard(event: event)
		}
	}
}

private struct ConfirmedEventHeader: View {
	let event: ConfirmedEvent

	private var phaseDates: [Date] {
		[event.startDate, event.endDate].compactMap(\.self)
	}

	var body: some View {
		TimelineView(.explicit(phaseDates)) { context in
			let phase = event.phase(at: context.date)
			let isLive = phase == .live
			let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
			EventSection {
				VStack(spacing: 14) {
					if let invite = event.invite {
						InviteArt(invite: invite)
							.frame(maxWidth: .infinity)
							.aspectRatio(16 / 9, contentMode: .fill)
							.clipShape(.rect(cornerRadius: 18, style: .continuous))
					}

					EventKicker(
						format: event.format,
						isConfirmed: phase == .scheduled,
						isLive: isLive,
						name: event.name?.value.string
					)

					Text(event.title)
						.font(.largeTitle.bold())
						.accessibilityAddTraits(.isHeader)

					if let start = event.startDate {
						VStack(spacing: 4) {
							Text(start.formatted(date: .complete, time: .shortened))
								.font(.subheadline.weight(.medium))
							if let location = event.location {
								Text(location)
									.font(.footnote)
									.foregroundStyle(.secondary)
							}
						}

						ConfirmedEventCountdownBadge(phase: phase, start: start)
					} else {
						Text(eventDayTitle(event.day))
							.font(.subheadline.weight(.medium))
					}

					ConfirmedEventActionRow(event: event, phase: phase)
				}
				.multilineTextAlignment(.center)
				.padding(24)
				.frame(maxWidth: .infinity)
				.background {
					if isLive {
						shape.fill(LinearGradient(colors: [.red.opacity(0.18), .red.opacity(0.04)], startPoint: .top, endPoint: .bottom))
					} else {
						shape.fill(LinearGradient(colors: [.appAccent.opacity(0.16), .appAccent.opacity(0.03)], startPoint: .top, endPoint: .bottom))
					}
				}
				.overlay {
					shape.strokeBorder(
						isLive ? Color.red.opacity(0.7) : Color.appAccent.opacity(0.55),
						lineWidth: isLive ? 1.75 : 1.25
					)
				}
				.padding(.top, 12)
			}
		}
	}
}

private struct ConfirmedEventCountdownBadge: View {
	let phase: ConfirmedEvent.Phase
	let start: Date

	var body: some View {
		switch phase {
			case .scheduled:
				TimelineView(.periodic(from: .now, by: 1)) { context in
					Label(countdownText(at: context.date), systemImage: "timer")
						.font(.headline.monospacedDigit())
						.padding(.horizontal, 14)
						.padding(.vertical, 7)
						.background(.thinMaterial, in: .capsule)
				}
			case .live:
				HStack(spacing: 6) {
					Circle()
						.fill(.white)
						.frame(width: 8, height: 8)
					Text("LIVE NOW")
						.font(.caption.weight(.bold))
					Text("·")
					Text(start, style: .timer)
						.font(.caption.weight(.semibold).monospacedDigit())
				}
				.foregroundStyle(.white)
				.padding(.horizontal, 14)
				.padding(.vertical, 7)
				.background(.red, in: .capsule)
			case .ended:
				Label("Event Concluded", systemImage: "checkmark.circle")
					.font(.footnote.weight(.medium))
					.foregroundStyle(.secondary)
					.padding(.horizontal, 12)
					.padding(.vertical, 6)
					.background(.quaternary, in: .capsule)
		}
	}

	private func countdownText(at now: Date) -> String {
		let remaining = max(0, Int(start.timeIntervalSince(now)))
		let days = remaining / 86400
		let hours = (remaining % 86400) / 3600
		let minutes = (remaining % 3600) / 60
		let seconds = remaining % 60
		return days > 0
			? String(format: "%dd %02dh %02dm %02ds", days, hours, minutes, seconds)
			: String(format: "%02dh %02dm %02ds", hours, minutes, seconds)
	}
}

private struct ConfirmedEventActionRow: View {
	let event: ConfirmedEvent
	let phase: ConfirmedEvent.Phase

	var body: some View {
		HStack(spacing: 10) {
			if let watch = event.watch {
				WatchMenu(watch: watch)
			}
			#if os(iOS)
				if phase != .ended {
					let isFollowing = PushManager.shared.isFollowingLiveActivity(for: event.id)
					Button {
						Task {
							if isFollowing {
								await PushManager.shared.endLiveActivity(for: event.id)
							} else {
								await PushManager.shared.startLiveActivity(for: event)
							}
						}
					} label: {
						Label(
							isFollowing ? "Following Live" : "Follow Live",
							systemImage: isFollowing ? "dot.radiowaves.left.and.right" : "bell.badge"
						)
						.font(.subheadline.weight(.semibold))
					}
					.buttonStyle(.borderedProminent)
					.buttonBorderShape(.capsule)
					.tint(phase == .live ? .red : .appAccent)
				}
			#endif
		}
		.padding(.top, 4)
	}
}

private struct ConfirmedEventLiveSection: View {
	let event: ConfirmedEvent
	let live: ConfirmedEvent.LiveState

	private var phaseDates: [Date] {
		[event.startDate, event.endDate].compactMap(\.self)
	}

	var body: some View {
		TimelineView(.explicit(phaseDates)) { context in
			let isLive = event.phase(at: context.date) == .live
			if isLive || !(live.announcements ?? []).isEmpty {
				EventSection(title: isLive ? "Live Coverage" : "Announcements") {
					VStack(alignment: .leading, spacing: 14) {
						if let status = live.status ?? live.headline {
							HStack(spacing: 8) {
								if isLive {
									Circle().fill(.red).frame(width: 8, height: 8)
								}
								Text(status)
									.font(.headline)
							}
							if let headline = live.headline, live.status != nil, headline != live.status {
								Text(headline)
									.font(.subheadline)
									.foregroundStyle(.secondary)
							}
						}
						if let announcements = live.announcements, !announcements.isEmpty {
							if live.status != nil || live.headline != nil {
								Divider()
							}
							VStack(alignment: .leading, spacing: 14) {
								ForEach(announcements, id: \.self) { item in
									HStack(alignment: .top, spacing: 12) {
										Image(systemName: item.symbol ?? "sparkles")
											.font(.title3)
											.foregroundStyle(.tint)
											.frame(width: 28)
										VStack(alignment: .leading, spacing: 2) {
											if let date = item.date {
												Text(date.formatted(date: .omitted, time: .shortened))
													.font(.caption)
													.foregroundStyle(.secondary)
											}
											Text(item.title).font(.headline)
											if let detail = item.detail {
												Text(detail).font(.subheadline).foregroundStyle(.secondary)
											}
										}
										Spacer(minLength: 0)
									}
								}
							}
						}
					}
					.eventCard()
				}
			}
		}
	}
}

private struct ConfirmedProductCard: View {
	@Environment(\.catalogue) private var catalogue
	let product: UpcomingEvent.Product

	var body: some View {
		let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
		let category = DeviceCategory(rawValue: product.category)
		VStack(alignment: .leading, spacing: 10) {
			Label {
				Text(product.name).font(.headline)
			} icon: {
				Image(systemName: category?.symbol ?? "questionmark").foregroundStyle(.tint)
			}
			if let note = product.note {
				Text(note)
					.font(.subheadline)
					.foregroundStyle(.secondary)
			}
			if let device = product.replaces.flatMap(catalogue.device) {
				Divider()
				Text("Would replace")
					.font(.caption)
					.foregroundStyle(.secondary)
				RouteLink(route: .device(device.id)) {
					CatalogueRow(title: device.name, showsChevron: true) { _ in
						DeviceArt(device: device)
					}
				}
			}
		}
		.padding(16)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(.thinMaterial, in: shape)
		.overlay {
			shape.strokeBorder(.primary.opacity(0.08), lineWidth: 1)
		}
	}
}

private struct ConfirmedEventSourcesSection: View {
	let sources: [String: Source]

	var body: some View {
		EventSection(title: "Sources") {
			VStack(alignment: .leading, spacing: 10) {
				ForEach(sources.keys.sorted(), id: \.self) { key in
					if let source = sources[key] {
						Link(destination: source.url) {
							HStack {
								VStack(alignment: .leading, spacing: 2) {
									Text(source.title).font(.subheadline.weight(.medium))
									Text(source.publisher).font(.caption).foregroundStyle(.secondary)
								}
								Spacer(minLength: 0)
								Image(systemName: "arrow.up.right")
									.font(.caption.weight(.semibold))
									.foregroundStyle(.secondary)
							}
						}
					}
				}
			}
			.eventCard()
		}
	}
}

#Preview("Sample live event") {
	NavigationStack {
		ConfirmedEventView(event: ConfirmedEvent.samples[0])
	}
	.environment(Browser())
}

#Preview("Sample confirmed event") {
	NavigationStack {
		ConfirmedEventView(event: ConfirmedEvent.samples[1])
	}
	.environment(Browser())
}
