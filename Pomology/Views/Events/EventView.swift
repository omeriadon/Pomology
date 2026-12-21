import Defaults
import SwiftUI

/// The page for an event that has happened.
struct EventView: View {
	@Environment(\.catalogue) private var catalogue
	@Default(.combineVariants) private var combineVariants
	let event: PastEvent

	var body: some View {
		let devices = catalogue.devices(at: event)
		let systems = catalogue.systems(at: event)
		let presenters = catalogue.presenters(for: event)
		let entries = DeviceEntry.rows(for: devices, combine: combineVariants, currentDeviceID: catalogue.currentDevice?.id)
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 30) {
				EventHeader(event: event, devices: devices.withoutRepeatedVariants, systems: systems)

				EventSection {
					Text(event.summary)
						.font(.title3)
						.fontDesign(.serif)
						.lineSpacing(4)
						.textSelection(.enabled)
				}

				EventFactsSection(event: event)

				if !event.highlights.isEmpty {
					EventHighlightsSection(event: event)
				}

				if !entries.isEmpty {
					EventDevicesSection(entries: entries, count: devices.count)
				}

				if !systems.isEmpty {
					EventSystemsSection(systems: systems)
				}

				if !presenters.isEmpty {
					EventSection(title: "Presented By") {
						VStack(spacing: 0) {
							ForEach(Array(presenters.enumerated()), id: \.element.id) { index, leader in
								if index > 0 { Divider() }
								RouteLink(route: .leader(leader.id)) {
									HStack(spacing: 12) {
										LeaderPortrait(leader: leader, size: 38)
										VStack(alignment: .leading, spacing: 2) {
											Text(leader.name)
												.font(.subheadline.weight(.semibold))
												.foregroundStyle(.primary)
											Text(leader.title)
												.font(.caption)
												.foregroundStyle(.secondary)
												.lineLimit(1)
										}
										Spacer(minLength: 8)
										Image(systemName: "chevron.right")
											.font(.caption2.weight(.semibold))
											.foregroundStyle(.tertiary)
									}
									.padding(.vertical, 10)
									.padding(.horizontal, 14)
									.contentShape(Rectangle())
								}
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

				EventSourcesSection(sources: event.sources)
			}
			.padding(.bottom, 20)
		}
		.detailHeaderScroll(isWhite: !devices.isEmpty)
		.returnsToTop(for: event.id)
		.shareLinkToolbar(.event(event.id), title: event.title)
	}
}

/// The photos on white, or the system icons, or the events symbol.
private struct EventHeader: View {
	let event: PastEvent
	let devices: [Device]
	let systems: [OperatingSystem]

	var body: some View {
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
}

private struct EventFactsSection: View {
	let event: PastEvent

	var body: some View {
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

private struct EventHighlightsSection: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@State private var showsAllHighlights = false
	let event: PastEvent

	private static let collapsedCount = 3

	private var visibleHighlights: [PastEvent.Highlight] {
		showsAllHighlights ? event.highlights : Array(event.highlights.prefix(Self.collapsedCount))
	}

	var body: some View {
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

	private func source(_ evidence: [Evidence]?) -> Source? {
		evidence?.first.flatMap { event.sources[$0.source] }
	}
}

private struct EventDevicesSection: View {
	let entries: [DeviceEntry]
	let count: Int

	var body: some View {
		EventSection(title: "Devices", detail: "\(count)") {
			VStack(alignment: .leading, spacing: 0) {
				ForEach(entries) { entry in
					DeviceListRow(entry: entry)
					if entry.id != entries.last?.id { Divider() }
				}
			}
			.eventCard()
		}
	}
}

private struct EventSystemsSection: View {
	let systems: [OperatingSystem]

	var body: some View {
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
}

private struct EventSourcesSection: View {
	@State private var showsSources = false
	let sources: [String: Source]

	var body: some View {
		EventSection {
			DisclosureGroup(isExpanded: $showsSources) {
				VStack(alignment: .leading, spacing: 14) {
					ForEach(sources.sorted { $0.key < $1.key }, id: \.key) { item in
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
				Text("Sources (\(sources.count))")
					.font(.title3.bold())
					.accessibilityAddTraits(.isHeader)
			}
			.eventCard()
		}
	}
}
