import Defaults
import SwiftUI

/// The page for an event that has happened.
struct EventView: View {
	@Environment(\.catalogue) private var catalogue
	@Default(.combineVariants) private var combineVariants
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@State private var showsAllHighlights = false
	@State private var showsSources = false
	let event: PastEvent

	private static let collapsedCount = 3

	private var visibleHighlights: [PastEvent.Highlight] {
		showsAllHighlights ? event.highlights : Array(event.highlights.prefix(Self.collapsedCount))
	}

	var body: some View {
		let devices = catalogue.devices(at: event)
		let systems = catalogue.systems(at: event)
		let entries = DeviceEntry.rows(for: devices, combine: combineVariants, currentDeviceID: catalogue.currentDevice?.id)
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 30) {
				header(devices: devices.withoutRepeatedVariants, systems: systems)

				EventSection {
					Text(event.summary)
						.font(.title3)
						.fontDesign(.serif)
						.lineSpacing(4)
						.textSelection(.enabled)
				}

				EventSection {
					VStack(spacing: 0) {
						if let name = event.name, let value = name.value.string {
							fact("Apple's Name", value, source: source(name.evidence))
							Divider()
						}
						fact("Date", eventDayTitle(event.day), source: source(event.date.evidence))
						Divider()
						fact("Format", event.format.title, source: nil)
					}
					.eventCard()
				}

				if !event.highlights.isEmpty {
					EventSection(title: "What Was Announced") {
						VStack(alignment: .leading, spacing: 18) {
							ForEach(visibleHighlights, id: \.self) { highlight in
								EventHighlight(symbol: highlight.symbol, title: highlight.title, detail: highlight.description)
									.contextMenu { SourceLink(source: source(highlight.evidence)) }
							}
							if event.highlights.count > Self.collapsedCount {
								Button(showsAllHighlights ? "Show Fewer" : "Show All \(event.highlights.count)") {
									withAnimation(reduceMotion ? nil : .snappy) { showsAllHighlights.toggle() }
								}
								.font(.subheadline.weight(.medium))
							}
						}
						.eventCard()
					}
				}

				if !entries.isEmpty {
					EventSection(title: "Devices", detail: "\(devices.count)") {
						VStack(alignment: .leading, spacing: 0) {
							ForEach(entries) { entry in
								DeviceListRow(entry: entry)
								if entry.id != entries.last?.id { Divider() }
							}
						}
						.eventCard()
					}
				}

				if !systems.isEmpty {
					EventSection(title: "Systems", detail: "\(systems.count)") {
						VStack(alignment: .leading, spacing: 0) {
							ForEach(systems) { system in
								RouteLink(route: .system(system.id)) {
									CatalogueRow(title: system.title) { side in
										SystemIcon(system: system, size: side)
									}
								}
								if system != systems.last { Divider() }
							}
						}
						.eventCard()
					}
				}

				if let invite = event.invite {
					EventSection(title: "Invitation") {
						InviteArt(invite: invite)
							.clipShape(.rect(cornerRadius: 20, style: .continuous))
					}
				}

				EventSection {
					DisclosureGroup(isExpanded: $showsSources) {
						VStack(alignment: .leading, spacing: 14) {
							ForEach(event.sources.sorted { $0.key < $1.key }, id: \.key) { item in
								Link(destination: item.value.url) {
									VStack(alignment: .leading, spacing: 2) {
										Text(item.value.title)
											.multilineTextAlignment(.leading)
										Text(item.value.publisher)
											.font(.caption)
											.foregroundStyle(.secondary)
									}
								}
							}
						}
						.frame(maxWidth: .infinity, alignment: .leading)
						.padding(.top, 10)
					} label: {
						Text("Sources (\(event.sources.count))")
							.font(.title3.bold())
							.accessibilityAddTraits(.isHeader)
					}
					.eventCard()
				}
			}
			.padding(.bottom, 20)
		}
		.detailHeaderScroll(isWhite: !devices.isEmpty)
		.returnsToTop(for: event.id)
		.shareLinkToolbar(.event(event.id), title: event.title)
	}

	/// The photos on white, or the system icons, or the events symbol.
	private func header(devices: [Device], systems: [OperatingSystem]) -> some View {
		DetailHeader(isWhite: !devices.isEmpty, title: event.title) {
			if !devices.isEmpty {
				let shown = Array(devices.prefix(6))
				let perRow = shown.count > 3 ? (shown.count + 1) / 2 : max(shown.count, 1)
				VStack(spacing: 14) {
					ForEach(Array(stride(from: 0, to: shown.count, by: perRow)), id: \.self) { start in
						HStack(spacing: 14) {
							ForEach(shown[start ..< min(start + perRow, shown.count)]) { device in
								DeviceArt(device: device)
							}
						}
					}
				}
			} else if !systems.isEmpty {
				HStack(spacing: 14) {
					ForEach(systems.prefix(3)) { system in
						SystemIcon(system: system, size: systems.count == 1 ? 200 : 96)
					}
				}
			} else {
				Image(AppTab.eventsSymbol)
					.font(.system(size: 130))
					.foregroundStyle(.tint)
					.accessibilityHidden(true)
			}
		} subtitle: {
			VStack(spacing: 6) {
				EventKicker(format: event.format, name: event.name?.value.string)
				Text(eventDayTitle(event.day))
					.foregroundStyle(.secondary)
				if let watch = event.watch, watch.youtube != nil || watch.appleTV != nil || watch.podcasts != nil {
					WatchMenu(watch: watch)
						.padding(.top, 6)
				}
			}
		}
	}

	private func source(_ evidence: [Evidence]?) -> Source? {
		evidence?.first.flatMap { event.sources[$0.source] }
	}

	private func fact(_ label: String, _ value: String, source: Source?) -> some View {
		HStack(alignment: .firstTextBaseline, spacing: 16) {
			Text(label).foregroundStyle(.secondary)
			Spacer(minLength: 0)
			Text(value).multilineTextAlignment(.trailing)
		}
		.padding(.vertical, 9)
		.contentShape(.rect)
		.accessibilityElement(children: .combine)
		.contextMenu { SourceLink(source: source) }
	}
}

/// One button that opens Apple's own uploads of an event, on whichever services have one.
private struct WatchMenu: View {
	let watch: PastEvent.WatchLinks

	var body: some View {
		Menu {
			if let url = watch.youtube {
				Link(destination: url) { Label("YouTube", systemImage: "play.rectangle.fill") }
			}
			if let url = watch.appleTV {
				Link(destination: url) { Label("Apple TV", systemImage: "appletv.fill") }
			}
			if let url = watch.podcasts {
				Link(destination: url) { Label("Apple Podcasts", systemImage: "headphones") }
			}
		} label: {
			Label("Watch", systemImage: "play.fill")
				.font(.subheadline.weight(.semibold))
		}
		.buttonStyle(.bordered)
		.buttonBorderShape(.capsule)
	}
}

/// The page for an officially confirmed upcoming or currently live event.
struct ConfirmedEventView: View {
	@Environment(\.catalogue) private var catalogue
	let event: ConfirmedEvent

	var body: some View {
		TimelineView(.periodic(from: .now, by: 1)) { context in
			let phase = event.phase(at: context.date)
			ScrollView {
				LazyVStack(alignment: .leading, spacing: 30) {
					header(phase: phase, now: context.date)

					EventSection {
						Text(event.summary)
							.font(.title3)
							.fontDesign(.serif)
							.lineSpacing(4)
					}

					if let live = event.live, phase == .live || !(live.announcements ?? []).isEmpty {
						liveCoverageSection(live: live, isLive: phase == .live)
					}

					if let products = event.products, !products.isEmpty {
						EventSection(title: "Expected Products", detail: "\(products.count)") {
							VStack(spacing: 14) {
								ForEach(products, id: \.self) { product in
									expectedProductCard(for: product)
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
						EventSection(title: "Sources") {
							VStack(alignment: .leading, spacing: 10) {
								ForEach(event.sources.keys.sorted(), id: \.self) { key in
									if let source = event.sources[key] {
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
				.padding(.bottom, 20)
			}
			.scrollEdgeEffectStyle(.soft, for: .all)
			.toolbarTitleDisplayMode(.inline)
			.returnsToTop(for: event.id)
		}
		.shareLinkToolbar(.event(event.id), title: event.title)
	}

	private func header(phase: ConfirmedEvent.Phase, now: Date) -> some View {
		let isLive = phase == .live
		let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
		return EventSection {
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
					.fontDesign(.serif)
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

					countdownBadge(phase: phase, start: start, now: now)
				} else {
					Text(eventDayTitle(event.day))
						.font(.subheadline.weight(.medium))
				}

				actionRow(phase: phase)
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

	@ViewBuilder
	private func countdownBadge(phase: ConfirmedEvent.Phase, start: Date, now: Date) -> some View {
		switch phase {
			case .scheduled:
				let remaining = max(0, Int(start.timeIntervalSince(now)))
				let days = remaining / 86400
				let hours = (remaining % 86400) / 3600
				let minutes = (remaining % 3600) / 60
				let seconds = remaining % 60
				let text = days > 0
					? String(format: "%dd %02dh %02dm %02ds", days, hours, minutes, seconds)
					: String(format: "%02dh %02dm %02ds", hours, minutes, seconds)
				Label(text, systemImage: "timer")
					.font(.headline.monospacedDigit())
					.padding(.horizontal, 14)
					.padding(.vertical, 7)
					.background(.thinMaterial, in: .capsule)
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

	private func actionRow(phase: ConfirmedEvent.Phase) -> some View {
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

	private func liveCoverageSection(live: ConfirmedEvent.LiveState, isLive: Bool) -> some View {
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

	private func expectedProductCard(for product: UpcomingEvent.Product) -> some View {
		let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
		let category = DeviceCategory(rawValue: product.category)
		return VStack(alignment: .leading, spacing: 10) {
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
					CatalogueRow(title: device.name) { _ in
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

/// The page for a predicted event. It's marked as a guess throughout, and only gives the month, quarter, half or year.
struct UpcomingEventView: View {
	@Environment(\.catalogue) private var catalogue
	let event: UpcomingEvent

	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 30) {
				header

				if let summary = event.summary {
					EventSection {
						Text(summary)
							.font(.title3)
							.fontDesign(.serif)
							.lineSpacing(4)
					}
				}

				if let products = event.products, !products.isEmpty {
					EventSection(title: "Expected Products", detail: "\(products.count)") {
						VStack(spacing: 14) {
							ForEach(products, id: \.self) { product in
								card(for: product)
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
			}
			.padding(.bottom, 20)
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
		.toolbarTitleDisplayMode(.inline)
		.returnsToTop(for: event.id)
		.shareLinkToolbar(.event(event.id), title: event.title)
	}

	private var header: some View {
		let expected = event.expected
		let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
		return EventSection {
			VStack(spacing: 14) {
				EventKicker(format: event.format, isPredicted: true)
				if let expected {
					Text(expected.title)
						.font(.system(.largeTitle, design: .serif, weight: .light))
						.foregroundStyle(.secondary)
				}
				Text(event.title)
					.font(.largeTitle.bold())
					.fontDesign(.serif)
					.accessibilityAddTraits(.isHeader)
				Label("A prediction. Apple hasn't announced this.", systemImage: "questionmark.circle")
					.font(.footnote)
					.foregroundStyle(.secondary)
			}
			.multilineTextAlignment(.center)
			.padding(28)
			.frame(maxWidth: .infinity)
			.background {
				shape.fill(LinearGradient(colors: [.appAccent.opacity(0.16), .appAccent.opacity(0.03)], startPoint: .top, endPoint: .bottom))
			}
			.overlay {
				shape.strokeBorder(Color.appAccent.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [8, 6]))
			}
			.accessibilityElement(children: .combine)
			.padding(.top, 12)
		}
	}

	private func card(for product: UpcomingEvent.Product) -> some View {
		let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
		let category = DeviceCategory(rawValue: product.category)
		return VStack(alignment: .leading, spacing: 10) {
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
					CatalogueRow(title: device.name) { _ in
						DeviceArt(device: device)
					}
				}
			}
		}
		.padding(16)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(.thinMaterial, in: shape)
		.overlay {
			shape.strokeBorder(.tertiary, style: StrokeStyle(lineWidth: 1, dash: [6, 5]))
		}
	}
}

/// A titled block of an event's page, in the same column as other pages.
private struct EventSection<Content: View>: View {
	var title: String?
	/// A small count beside the title.
	var detail: String?
	@ViewBuilder var content: Content

	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			if let title {
				HStack(alignment: .firstTextBaseline) {
					Text(title)
						.font(.title2.bold())
						.accessibilityAddTraits(.isHeader)
					if let detail {
						Text(detail)
							.font(.subheadline)
							.foregroundStyle(.secondary)
					}
				}
			}
			content
		}
		.frame(maxWidth: 680, alignment: .leading)
		.padding(.horizontal, 20)
		.frame(maxWidth: .infinity)
	}
}

private extension View {
	/// A quiet rounded panel that groups the rows of one section.
	func eventCard() -> some View {
		padding(.horizontal, 16)
			.padding(.vertical, 12)
			.frame(maxWidth: .infinity, alignment: .leading)
			.background(.thinMaterial, in: .rect(cornerRadius: 22, style: .continuous))
			.overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(.primary.opacity(0.06), lineWidth: 1) }
	}
}

private struct EventHighlight: View {
	let symbol: String
	let title: String
	let detail: String?

	var body: some View {
		HStack(alignment: .top, spacing: 14) {
			Image(systemName: symbol)
				.font(.title2)
				.foregroundStyle(.tint)
				.frame(width: 36)
				.accessibilityHidden(true)
			VStack(alignment: .leading, spacing: 3) {
				Text(title).font(.headline)
				if let detail {
					Text(detail).foregroundStyle(.secondary)
				}
			}
			Spacer(minLength: 0)
		}
		.contentShape(.rect)
		.accessibilityElement(children: .combine)
	}
}

private struct SourceLink: View {
	let source: Source?

	var body: some View {
		if let source {
			Link(destination: source.url) { Label("Open Source", systemImage: "safari") }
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

#Preview("Sample prediction") {
	NavigationStack {
		UpcomingEventView(event: UpcomingEvent.samples[1])
	}
	.environment(Browser())
}
