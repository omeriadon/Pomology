import SwiftUI

/// Search across the whole catalogue: devices, chips and accessories, software, events, betas and the glossary.
/// Before anything is typed it shows the home hub.
struct SearchView: View {
	/// Enough of each kind to find something, without one burying the rest.
	private static let limit = 20

	@Environment(\.catalogue) private var catalogue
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

	var body: some View {
		@Bindable var browser = browser
		let query = browser.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
		let results = Results(query: query, in: catalogue, limit: Self.limit)
		List {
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
		.listStyle(.inset)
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
					CatalogueRow(title: throwback.title, detail: "\(throwback.verb) \(throwback.yearsAgoText)") { _ in
						throwbackArt(throwback)
					}
				}
			}
		}
		if !content.betas.isEmpty {
			Section {
				ForEach(content.betas) { timeline in
					RouteLink(route: .betaTimeline(timeline.id)) {
						CatalogueRow(title: timeline.title, detail: HomeContent.nextStep(of: timeline)) { _ in
							betaArt(timeline)
						}
					}
				}
			} header: {
				Text("Upcoming Betas")
			} footer: {
				Text("Predictions, not confirmed by Apple.")
			}
		}
		if !content.events.isEmpty {
			Section {
				ForEach(content.events) { event in
					RouteLink(route: .event(event.id)) {
						CatalogueRow(title: event.title, detail: event.detail) { _ in
							Image(AppTab.eventsSymbol)
						}
					}
				}
			} header: {
				Text("Upcoming Events")
			} footer: {
				if content.events.contains(where: \.isPredicted) {
					Text("Dates for predicted events are rumours and may change.")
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
							.lineLimit(3)
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					.contentShape(.rect)
				}
			}
		}
	}

	@ViewBuilder private func throwbackArt(_ item: HomeContent.Throwback) -> some View {
		switch item.art {
			case let .device(device): DeviceArt(device: device)
			case let .system(system): SystemIcon(system: system, size: 40)
			case .event: Image(AppTab.eventsSymbol)
			case let .beta(timeline): betaArt(timeline)
		}
	}

	@ViewBuilder private func betaArt(_ timeline: BetaTimeline) -> some View {
		if let system = catalogue.system(timeline.systemID) {
			SystemIcon(system: system, size: 40)
		} else {
			Image(systemName: timeline.platform.symbol)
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
