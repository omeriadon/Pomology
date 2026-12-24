import Defaults
import SwiftData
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
		.shareCardToolbar(.event(event.id), title: displayTitle, artwork: ShareCardArtwork(asset: event.icon?.asset)) {
			EventShareCard(event: event, title: displayTitle)
		}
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
				if let watch = event.watch, watch.youtube != nil || watch.appleTV != nil || watch.podcasts != nil || watch.youtubeUnofficial != nil {
					WatchMenu(watch: watch)
						.padding(.top, 6)
				}
			}
		}
	}
}

private struct EventAnnouncedSection: View {
	let event: PastEvent
	let entries: [DeviceEntry]

	var body: some View {
		EventSection(title: "Announced") {
			VStack(alignment: .leading, spacing: 0) {
				EventHighlightList(highlights: event.highlights, sources: event.sources)
				if !event.highlights.isEmpty, !entries.isEmpty {
					Divider()
				}
				ForEach(entries) { entry in
					DeviceListRow(entry: entry, showsChevron: true)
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
						CatalogueRow(title: system.title, showsChevron: true) { side in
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

#if DEBUG
	/// An event with only an unofficial video, decoded so the preview doesn't depend on what's downloaded.
	private struct EventWatchPreview: View {
		var body: some View {
			if let event = try? JSONDecoder().decode(PastEvent.self, from: Data(Self.sample.utf8)) {
				NavigationStack { EventView(event: event) }
					.environment(Browser())
					.environment(SavedLibrary(context: PomologyStore.container.mainContext))
			} else {
				Text("The sample didn't decode.")
			}
		}

		private static let sample = """
		{"id": "event-2017-09-13", "title": "iPhone X and iPhone 8", "format": "keynote", "date": {"value": "2017-09-13", "evidence": []},
		"summary": "Sample", "devices": ["iphone-8", "iphone-x"], "systems": [], "highlights": [], "sources": {},
		"watch": {"youtubeUnofficial": "https://www.youtube.com/watch?v=AAAAAAAAAAA"}}
		"""
	}

	#Preview("Phone", traits: .fixedLayout(width: 393, height: 900)) {
		EventWatchPreview().preferredColorScheme(.light)
	}

	#Preview("Phone, dark", traits: .fixedLayout(width: 393, height: 900)) {
		EventWatchPreview().preferredColorScheme(.dark)
	}

	#Preview("Mac", traits: .fixedLayout(width: 1100, height: 900)) {
		EventWatchPreview().preferredColorScheme(.light)
	}

	#Preview("Mac, dark", traits: .fixedLayout(width: 1100, height: 900)) {
		EventWatchPreview().preferredColorScheme(.dark)
	}
#endif
