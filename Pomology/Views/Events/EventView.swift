import Defaults
import SwiftUI

/// The page for an event that has happened.
struct EventView: View {
	@Environment(\.catalogue) private var catalogue
	@Default(.combineVariants) private var combineVariants
	let event: PastEvent

	private var displayTitle: String {
		event.name?.value.string ?? event.title
	}

	var body: some View {
		let devices = catalogue.devices(at: event)
		let systems = catalogue.systems(at: event)
		let presenters = catalogue.presenters(for: event)
		let entries = DeviceEntry.rows(for: devices, combine: combineVariants, currentDeviceID: catalogue.currentDevice?.id)
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 30) {
				EventHeader(event: event, title: displayTitle)

				EventFactsSection(event: event)

				if !event.highlights.isEmpty || !entries.isEmpty {
					EventAnnouncedSection(event: event, entries: entries)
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
					EventSection(title: "Poster") {
						InviteArt(invite: invite)
							.clipShape(.rect(cornerRadius: 20, style: .continuous))
					}
				}
			}
			.padding(.bottom, 20)
		}
		.detailHeaderScroll(isWhite: false)
		.returnsToTop(for: event.id)
		.shareLinkToolbar(.event(event.id), title: displayTitle)
	}
}

/// The circular event icon, or the events symbol when there is none.
private struct EventHeader: View {
	let event: PastEvent
	let title: String

	var body: some View {
		DetailHeader(isWhite: false, title: title) {
			EventIcon(event: event, size: 180, quality: .large)
		} subtitle: {
			VStack(spacing: 6) {
				EventKicker(format: event.format)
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

private struct EventAnnouncedSection: View {
	let event: PastEvent
	let entries: [DeviceEntry]

	var body: some View {
		EventSection(title: "Announced") {
			VStack(alignment: .leading, spacing: 0) {
				ForEach(Array(event.highlights.enumerated()), id: \.element) { index, highlight in
					if index > 0 { Divider() }
					EventHighlight(symbol: highlight.symbol, title: highlight.title, detail: highlight.description)
						.padding(.vertical, 10)
						.contextMenu { SourceLink(source: source(highlight.evidence)) }
				}
				if !event.highlights.isEmpty, !entries.isEmpty {
					Divider()
				}
				ForEach(entries) { entry in
					DeviceListRow(entry: entry)
					if entry.id != entries.last?.id { Divider() }
				}
			}
			.eventCard()
		}
	}

	private func source(_ evidence: [Evidence]?) -> Source? {
		evidence?.first.flatMap { event.sources[$0.source] }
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
