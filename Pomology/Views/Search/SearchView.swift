import ColorfulX
import SwiftUI

/// Search across the whole catalogue: devices, chips and accessories, software, events, betas and the glossary.
/// Before anything is typed it shows the home hub.
struct SearchView: View {
	/// Enough of each kind to find something, without one burying the rest.
	private static let limit = 20
	private static let debounceDelay: Duration = .milliseconds(250)

	@Environment(\.catalogue) private var catalogue
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.isWideWindow) private var isWideWindow
	@Environment(Browser.self) private var browser
	@FocusState private var isTyping: Bool
	/// The last request to start typing that was acted on.
	@State private var answeredFocusRequests = 0
	/// The last request to run search immediately (e.g. Spotlight continuation) that was acted on.
	@State private var answeredSubmitRequests = 0
	@State private var hub: HomeContent?
	@State private var results = SearchResults()
	@State private var isSearching = false
	@State private var searchTask: Task<Void, Never>?
	/// What the results on screen are complete for, so coming back to the page doesn't search again.
	@State private var finishedSearch: (query: String, catalogue: Catalogue)?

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
		let showsHub = query.isEmpty && !isTyping
		searchList(showsHub: showsHub)
			.scrollContentBackground(query.isEmpty ? .hidden : .automatic)
			.background {
				if query.isEmpty {
					ColorfulView(color: backgroundColours, speed: .constant(0.15))
						.ignoresSafeArea()
				}
			}
			.scrollEdgeEffectStyle(.soft, for: .all)
			.scrollDismissesKeyboard(.immediately)
			.animation(.smooth(duration: 0.25), value: showsHub)
			.overlay {
				if !query.isEmpty, !isSearching, results.isEmpty {
					ContentUnavailableView.search(text: query)
				}
			}
		#if os(iOS)
			.modifier(
				IOSSearchModifier(
					text: $browser.searchText,
					isTyping: $isTyping,
					isWideWindow: isWideWindow,
					showsTitle: showsHub,
					onSubmit: { scheduleSearch(immediate: true) }
				)
			)
		#else
			.searchable(text: $browser.searchText, prompt: Text("Search"))
			.searchFocused($isTyping)
			.onSubmit(of: .search) { scheduleSearch(immediate: true) }
			.commandsSearchFocus()
			.safeAreaBar(edge: .top) {
				if showsHub {
					PomologyTitle()
						.transition(.opacity)
				}
			}
			.animation(.smooth(duration: 0.25), value: showsHub)
		#endif
			.onChange(of: browser.searchFocusRequests, initial: true) { _, requests in
				guard requests != answeredFocusRequests else { return }
				answeredFocusRequests = requests
				isTyping = browser.searchText.isEmpty
			}
			.onChange(of: browser.searchSubmitRequests, initial: true) { _, requests in
				guard requests != answeredSubmitRequests else { return }
				answeredSubmitRequests = requests
				scheduleSearch(immediate: true)
			}
			.onChange(of: browser.searchText) { _, _ in
				scheduleSearch(immediate: false)
			}
			.onAppear {
				if !query.isEmpty, results.isEmpty, !isSearching {
					scheduleSearch(immediate: true)
				}
			}
			.onDisappear {
				searchTask?.cancel()
				searchTask = nil
			}
			.task(id: hubKey) {
				hub = HomeContent(in: catalogue)
				let current = browser.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
				if !current.isEmpty, finishedSearch?.query != current || finishedSearch?.catalogue !== catalogue {
					scheduleSearch(immediate: true)
				}
			}
	}

	private func searchList(showsHub: Bool) -> some View {
		List {
			Group {
				if showsHub, let hub {
					HomeHubSections(content: hub)
				}
				SearchResultsSections(results: results)
			}
			.listRowBackground(Rectangle().fill(.ultraThinMaterial))
		}
		.animation(.smooth(duration: 0.28), value: results)
		#if os(iOS)
			.listStyle(.insetGrouped)
		#else
			.listStyle(.inset)
		#endif
	}

	private func scheduleSearch(immediate: Bool) {
		searchTask?.cancel()
		finishedSearch = nil
		let query = browser.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !query.isEmpty else {
			isSearching = false
			withAnimation(.smooth(duration: 0.25)) {
				results = SearchResults()
			}
			return
		}

		let currentCatalogue = catalogue
		isSearching = true
		searchTask = Task {
			if !immediate {
				try? await Task.sleep(for: Self.debounceDelay)
				guard !Task.isCancelled else { return }
			}
			for await snapshot in GlobalSearch.stream(query: query, in: currentCatalogue, pages: AppPage.all(in: currentCatalogue), limit: Self.limit) {
				guard !Task.isCancelled else { return }
				withAnimation(.smooth(duration: 0.28)) {
					results = snapshot
				}
			}
			guard !Task.isCancelled else { return }
			isSearching = false
			finishedSearch = (query, currentCatalogue)
		}
	}
}
