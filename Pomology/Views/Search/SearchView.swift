import ColorfulX
import SwiftData
import SwiftUI

/// Search across the whole catalogue: devices, chips and accessories, software, events, betas and the glossary.
/// Before anything is typed it shows the home hub.
struct SearchView: View {
	/// Enough of each kind to find something, without one burying the rest.
	private static let limit = 20

	@Environment(\.catalogue) private var catalogue
	@Environment(\.colorScheme) private var colorScheme
	@Environment(Browser.self) private var browser
	@FocusState private var isTyping: Bool
	/// The last request to start typing that was acted on.
	@State private var answeredFocusRequests = 0
	/// Today's picks for the hub. The sections are written into the List itself, not in a view of their own, because
	/// a List only turns sections into sections when they come straight from its own content.
	@State private var hub: HomeContent?

	private var hubKey: HomeKey {
		HomeKey(
			day: HomeContent.dayKey(),
			devices: catalogue.devices.count,
			events: catalogue.events.count + catalogue.upcomingEvents.count + catalogue.confirmedEvents.count,
			terms: catalogue.glossary.count
		)
	}

	/// Plain greys, close to the system's own background in each appearance.
	private var backgroundColours: [Color] {
		(colorScheme == .dark ? [0.04, 0.09, 0.13] : [0.97, 0.91, 0.94]).map { Color(white: $0) }
	}

	var body: some View {
		@Bindable var browser = browser
		let query = browser.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
		let results = Results(query: query, in: catalogue, limit: Self.limit)
		List {
			Group {
				if query.isEmpty, let hub {
					hubSections(hub)
				}
				if !results.devices.isEmpty {
					Section("Devices") {
						ForEach(results.devices) { device in
							DeviceListRow(entry: DeviceEntry(variants: [device]))
						}
					}
				}
				if !results.parts.isEmpty {
					Section("Chips and Accessories") {
						ForEach(results.parts) { part in
							row(.part(part.id), title: part.name, detail: part.type.title) {
								if let asset = part.imageAsset {
									CatalogueImage(asset: asset, quality: .thumbnail) { part.type.icon }
										.scaledToFit()
								} else {
									part.type.icon
								}
							}
						}
					}
				}
				if !results.systems.isEmpty {
					Section("Software") {
						ForEach(results.systems) { system in
							RouteLink(route: .system(system.id)) {
								CatalogueRow(title: system.title) { SystemIcon(system: system, size: $0) }
							}
						}
					}
				}
				if !results.events.isEmpty {
					Section("Apple Events") {
						ForEach(results.events, id: \.id) { event in
							row(.event(event.id), title: event.title, detail: event.dateText) {
								Image(AppTab.eventsSymbol)
							}
						}
					}
				}
				if !results.betas.isEmpty {
					Section("Beta Timelines") {
						ForEach(results.betas) { timeline in
							row(.betaTimeline(timeline.id), title: timeline.title) {
								Image(systemName: AppTab.betasSymbol)
							}
						}
					}
				}
				if !results.terms.isEmpty {
					Section("Glossary") {
						ForEach(results.terms) { term in
							row(.glossaryTerm(term.id), title: term.term) {
								Image(systemName: "character.book.closed")
							}
						}
					}
				}
			}
			.listRowBackground(Rectangle().fill(.ultraThinMaterial))
		}
		#if os(iOS)
		.listStyle(.insetGrouped)
		#else
		.listStyle(.inset)
		#endif
		.environment(\.compactRows, true)
		.scrollContentBackground(query.isEmpty ? .hidden : .automatic)
		.background {
			if query.isEmpty {
				ColorfulView(color: backgroundColours, speed: .constant(0.15))
					.ignoresSafeArea()
			}
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
		.scrollDismissesKeyboard(.immediately)
		.overlay {
			if !query.isEmpty, results.isEmpty {
				ContentUnavailableView.search(text: query)
			}
		}
		#if os(iOS)
		// Always out, and at the top, so the tab bar has the bottom to itself.
		.searchable(text: $browser.searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search"))
		#else
		.searchable(text: $browser.searchText, prompt: Text("Search"))
		#endif
		.searchFocused($isTyping)
		.commandsSearchFocus()
		.onChange(of: browser.searchFocusRequests, initial: true) { _, requests in
			guard requests != answeredFocusRequests else { return }
			answeredFocusRequests = requests
			isTyping = browser.searchText.isEmpty
		}
		.toolbarTitleView("Search")
		.task(id: hubKey) { hub = HomeContent(in: catalogue) }
	}

	@ViewBuilder private func hubSections(_ content: HomeContent) -> some View {
		if let throwback = content.throwback {
			Section("On This Day") {
				RouteLink(route: throwback.route) {
					CatalogueRow(title: throwback.title, detail: "\(throwback.verb) \(throwback.yearsAgoText)") { size in
						throwbackArt(throwback, size: size)
					}
				}
			}
		}
		if !content.betas.isEmpty {
			Section {
				ForEach(content.betas) { platform in
					betaRow(platform)
				}
			} header: {
				Text("Betas")
			}
		}
		if !content.events.isEmpty {
			Section {
				ForEach(content.events) { event in
					// The card is the whole row, with no insets or arrow taking width from it.
					RouteLink(route: .event(event.id), insets: EdgeInsets()) {
						EventCard(event: event)
					}
					.navigationLinkIndicatorVisibility(.hidden)
					.listRowBackground(Color.clear)
					.listRowSeparator(.hidden)
				}
			} header: {
				Text("Upcoming Events")
			}
		}
		if let event = content.latestEvent {
			Section("Latest Event") {
				RouteLink(route: .event(event.id)) {
					CatalogueRow(title: event.title, detail: eventDayTitle(event.day)) { _ in
						Image(AppTab.eventsSymbol)
					}
				}
			}
			Section("Latest Devices") {
				ForEach(DeviceEntry.rows(for: content.latestDevices, combine: true, currentDeviceID: nil)) { entry in
					DeviceListRow(entry: entry)
				}
			}
		}
		if !content.announced.isEmpty {
			Section("Announced, Not on Sale Yet") {
				ForEach(content.announced) { device in
					DeviceListRow(entry: DeviceEntry(variants: [device]))
				}
			}
		}
		if let term = content.term {
			Section("Glossary Word of the Day") {
				RouteLink(route: .glossaryTerm(term.id)) {
					VStack(alignment: .leading, spacing: 4) {
						Text(term.term)
							.font(.headline)
						Text(term.definition)
							.font(.subheadline)
							.foregroundStyle(.secondary)
							.lineLimit(5)
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					.contentShape(.rect)
					.padding(.vertical, 6)
				}
			}
		}
	}

	/// A platform's newest beta above its next one.
	@ViewBuilder private func betaRow(_ platform: HomeContent.PlatformBetas) -> some View {
		if let timeline = (platform.latest ?? platform.next)?.timeline {
			RouteLink(route: .betaTimeline(timeline.id)) {
				HStack(spacing: 10) {
					Image(systemName: platform.id.symbol)
						.foregroundStyle(.secondary)
						.frame(width: 24)

					VStack(alignment: .leading) {
						Text(platform.id.rawValue)
							.font(.subheadline.weight(.semibold))

						VStack {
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
				}
				.contentShape(.rect)
			}
		}
	}

	@ViewBuilder private func throwbackArt(_ item: HomeContent.Throwback, size: CGFloat) -> some View {
		switch item.art {
			case let .device(device): DeviceArt(device: device)
			case let .system(system): SystemIcon(system: system, size: size)
			case .event: Image(AppTab.eventsSymbol)
			case let .beta(timeline):
				if let system = catalogue.system(timeline.systemID) {
					SystemIcon(system: system, size: size)
				} else {
					Image(systemName: timeline.platform.symbol)
				}
		}
	}

	private func row(_ route: Route, title: String, detail: String? = nil, @ViewBuilder art: @escaping () -> some View) -> some View {
		RouteLink(route: route) {
			CatalogueRow(title: title, detail: detail) { _ in art() }
		}
	}

	private struct Results {
		var devices: [Device] = []
		var parts: [Part] = []
		var systems: [OperatingSystem] = []
		var events: [EventEntity] = []
		var betas: [BetaTimeline] = []
		var terms: [GlossaryTerm] = []

		var isEmpty: Bool {
			devices.isEmpty && parts.isEmpty && systems.isEmpty && events.isEmpty && betas.isEmpty && terms.isEmpty
		}

		init(query: String, in catalogue: Catalogue, limit: Int) {
			guard !query.isEmpty else { return }
			if let scores = DeviceSearch.scores(for: catalogue.devices, query: query, in: catalogue) {
				devices = Array(
					catalogue.devices
						.filter { scores[$0.id] != nil }
						.sorted { (scores[$0.id] ?? 0) > (scores[$1.id] ?? 0) }
						.prefix(limit)
				)
			}
			func first<Item>(_ items: [Item], _ text: (Item) -> String) -> [Item] {
				Array(items.filter { matches(text($0), query) }.prefix(limit))
			}
			parts = first(catalogue.parts(in: Part.Kind.allCases)) { "\($0.name) \($0.type.title)" }
			systems = first(catalogue.systems) { $0.title }
			events = first(EventEntity.all(in: catalogue)) { "\($0.title) \($0.dateText)" }
			betas = first(catalogue.betaTimelines) { "\($0.title) beta" }
			terms = first(catalogue.glossary.flatMap(\.terms)) { "\($0.term) \($0.aka ?? "")" }
		}
	}
}

#Preview("TEMP hub") {
	NavigationStack {
		SearchView()
	}
	.environment(Browser())
	.environment(SavedLibrary(context: PomologyStore.container.mainContext))
	.preferredColorScheme(.dark)
	.frame(width: 500, height: 1100)
}
