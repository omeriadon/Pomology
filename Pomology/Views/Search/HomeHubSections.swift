import SwiftUI

struct HomeHubSections: View {
	let content: HomeContent

	var body: some View {
		throwbackSection
		betasSection
		upcomingEventsSection
		latestEventSections
		announcedSection
		HomeServicesSection()
		if let term = content.term {
			HomeGlossarySection(term: term)
		}
	}

	@ViewBuilder private var throwbackSection: some View {
		if let throwback = content.throwback {
			Section("On This Day") {
				RouteLink(route: throwback.route) {
					HubRow(title: throwback.title, detail: "\(throwback.verb) \(throwback.yearsAgoText)") { size in
						HomeThrowbackArt(item: throwback, size: size)
					}
				}
			}
		}
	}

	@ViewBuilder private var betasSection: some View {
		if !content.betas.isEmpty {
			Section("Betas") {
				ForEach(content.betas) { platform in
					HomeBetaRow(platform: platform)
				}
			}
		}
	}

	@ViewBuilder private var upcomingEventsSection: some View {
		if !content.events.isEmpty {
			Section("Upcoming Events") {
				ForEach(content.events) { event in
					// The card is the whole row, with no insets or arrow taking width from it.
					RouteLink(route: .event(event.id), insets: EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0)) {
						EventCard(event: event)
					}
					.navigationLinkIndicatorVisibility(.hidden)
					.listRowBackground(Color.clear)
					.listRowSeparator(.hidden)
				}
			}
		}
	}

	@ViewBuilder private var latestEventSections: some View {
		if let event = content.latestEvent {
			Section("Latest Event") {
				RouteLink(route: .event(event.id)) {
					HubRow(title: event.title, detail: eventDayTitle(event.day)) { side in
						EventIcon(event: event, size: side)
					}
				}
			}
			Section("Latest Devices") {
				ForEach(DeviceEntry.rows(for: content.latestDevices, combine: true, currentDeviceID: nil)) { entry in
					HubDeviceRow(entry: entry)
				}
			}
		}
	}

	@ViewBuilder private var announcedSection: some View {
		if !content.announced.isEmpty {
			Section("Announced, Not on Sale Yet") {
				ForEach(content.announced) { device in
					HubDeviceRow(entry: DeviceEntry(variants: [device]))
				}
			}
		}
	}
}

private struct HomeServicesSection: View {
	@Environment(\.catalogue) private var catalogue

	var body: some View {
		if !catalogue.services.isEmpty {
			Section {
				RouteLink(route: .services) {
					HubRow(title: String(localized: "Services"), detail: String(localized: "Apple's subscriptions, plans and prices")) { _ in
						Image(systemName: AppTab.servicesSymbol)
					}
				}
			}
		}
	}
}

private struct HomeGlossarySection: View {
	@Environment(\.replacesDetail) private var replacesDetail
	let term: GlossaryTerm

	var body: some View {
		Section("Glossary Word of the Day") {
			RouteLink(route: .glossaryTerm(term.id)) {
				HStack(spacing: 12) {
					VStack(alignment: .leading, spacing: 4) {
						Text(term.term)
							.font(.headline)
						Text(term.definition)
							.font(.subheadline)
							.foregroundStyle(.secondary)
							.lineLimit(5)
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					if replacesDetail {
						Image(systemName: "chevron.right")
							.font(.footnote.weight(.semibold))
							.foregroundStyle(.tertiary)
							.accessibilityHidden(true)
					}
				}
				.contentShape(.rect)
				.padding(.vertical, 13)
			}
		}
	}
}

/// A platform's newest beta above its next one.
private struct HomeBetaRow: View {
	@Environment(\.replacesDetail) private var replacesDetail
	let platform: HomeContent.PlatformBetas

	var body: some View {
		if let timeline = (platform.latest ?? platform.next)?.timeline {
			RouteLink(route: .betaTimeline(timeline.id)) {
				HStack(spacing: 10) {
					Image(systemName: platform.id.symbol)
						.foregroundStyle(.secondary)
						.frame(width: 24)

					VStack(alignment: .leading, spacing: 11) {
						Text(platform.id.rawValue)
							.font(.subheadline.weight(.semibold))

						VStack(alignment: .leading, spacing: 4) {
							if let latest = platform.latest {
								Text(latest.text)
							}
							if let next = platform.next {
								Text("Next: \(next.text)")
									.foregroundStyle(.secondary)
							}
						}
						.font(.caption)
					}
					Spacer(minLength: 0)
					if replacesDetail {
						Image(systemName: "chevron.right")
							.font(.footnote.weight(.semibold))
							.foregroundStyle(.tertiary)
							.accessibilityHidden(true)
					}
				}
				.padding(.vertical, 8)
				.contentShape(.rect)
			}
		}
	}
}

private struct HomeThrowbackArt: View {
	@Environment(\.catalogue) private var catalogue
	let item: HomeContent.Throwback
	let size: CGFloat

	var body: some View {
		switch item.art {
			case let .device(device): DeviceArt(device: device)
			case let .system(system): SystemIcon(system: system, size: size)
			case let .event(event): EventIcon(event: event, size: size)
			case let .beta(timeline):
				if let system = catalogue.system(timeline.systemID) {
					SystemIcon(system: system, size: size)
				} else {
					Image(systemName: timeline.platform.symbol)
				}
		}
	}
}
