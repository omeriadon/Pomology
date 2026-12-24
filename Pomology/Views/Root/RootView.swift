import SwiftData
import SwiftUI

/// The same screens everywhere. Adapts to window size between a split view and a tab bar.
///
/// Each column is a view of its own that reads only what it shows, so picking a device redraws the device's page
/// and not the sidebar, the list and the toolbar with it. Don't read where you are in the app in this view's body.
struct RootView: View {
	var body: some View {
		Group {
			#if os(macOS)
				WideWindow(isRoomy: false)
			#else
				GeometryReader { proxy in
					if proxy.size.width >= 670, proxy.size.height >= 500 {
						WideWindow(isRoomy: proxy.size.width >= 1000)
					} else {
						NarrowWindow()
					}
				}
			#endif
		}
		.background { NavigationKeeper() }
	}
}

/// Keeps the sidebar, the open tab and the history agreeing with each other. Draws nothing: it's separate so that
/// following every change doesn't redraw the window.
private struct NavigationKeeper: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.modelContext) private var modelContext
	@Environment(Browser.self) private var browser
	@Environment(SavedLibrary.self) private var library
	@Environment(\.scenePhase) private var scenePhase

	var body: some View {
		Color.clear
			.accessibilityHidden(true)
			.task { await start() }
			.onChange(of: browser.location, locationChanged)
			.onChange(of: scenePhase, scenePhaseChanged)
			.onChange(of: browser.tab) { _, newValue in showTab(newValue) }
			// Back, forward and Go in the menu bar belong to main windows.
			.focusedSceneValue(\.mainCatalogue, catalogue)
	}

	private func start() async {
		showTab(browser.tab)
		ensureDetail()
		browser.remember(browser.location)
		await CloudSync.keepFresh(context: modelContext)
	}

	private func locationChanged(_ old: BrowseLocation, _ new: BrowseLocation) {
		// The sidebar picks its page as it changes. Links and the narrow window's menus may not have.
		if old.destination != new.destination {
			ensureDetail()
			revealTab(for: new.destination)
		}
		browser.remember(browser.location)
	}

	private func scenePhaseChanged(_: ScenePhase, _ newValue: ScenePhase) {
		if newValue == .active {
			Task { await CloudSync.nudge(context: modelContext) }
		}
	}

	private func ensureDetail() {
		let detail = browser.detail(for: browser.location.destination, in: catalogue, library: library)
		if browser.detailSelection != detail { browser.detailSelection = detail }
	}

	private func revealTab(for destination: SidebarDestination) {
		switch destination {
			case .category: browser.reveal(.devices)
			case .software: browser.reveal(.software)
			case .collection: browser.reveal(.collection)
			case .chips: browser.reveal(.chips)
			case let .accessory(kind): browser.reveal(.accessory(kind))
			case .events: browser.reveal(.events)
			case .betas: browser.reveal(.betas)
			case .glossary: browser.reveal(.glossary)
			case .leadership: browser.reveal(.leadership)
			case .services: browser.reveal(.services)
			case .wallpapers: browser.reveal(.wallpapers)
			case .environments: browser.reveal(.environments)
			case .search: browser.reveal(.search)
			case .more:
				switch browser.detailSelection {
					case .events?, .event(_)?: browser.reveal(.events)
					case .betas?, .betaTimeline(_)?: browser.reveal(.betas)
					case .glossary?, .glossaryTerm(_)?: browser.reveal(.glossary)
					case .leadership?, .leader(_)?: browser.reveal(.leadership)
					case .services?, .service(_)?: browser.reveal(.services)
					case .wallpapers?: browser.reveal(.wallpapers)
					case .environments?, .environment(_)?: browser.reveal(.environments)
					case .utilities?, .utility(_)?: browser.reveal(.utilities)
					default: if browser.tab != .about { browser.reveal(.settings) }
				}
		}
	}

	/// Moves the sidebar to the column a tab shows, so a restored tab and the wide window agree.
	private func showTab(_ tab: AppTab) {
		let destination: SidebarDestination
		switch tab {
			case .devices:
				if case .category = browser.sidebarSelection { return }
				destination = .category(browser.category)
			case .software:
				destination = .software
			case .search:
				destination = .search
			case .chips:
				destination = .chips
			case let .accessory(kind):
				destination = .accessory(kind)
			case .collection:
				destination = .collection(browser.collectionSection)
			case .events:
				#if os(macOS)
					destination = .events
				#else
					destination = .more
				#endif
			case .betas:
				#if os(macOS)
					destination = .betas
				#else
					destination = .more
				#endif
			case .glossary:
				#if os(macOS)
					destination = .glossary
				#else
					destination = .more
				#endif
			case .leadership:
				#if os(macOS)
					destination = .leadership
				#else
					destination = .more
				#endif
			case .services:
				#if os(macOS)
					destination = .services
				#else
					destination = .more
				#endif
			case .wallpapers:
				#if os(macOS)
					destination = .wallpapers
				#else
					destination = .more
				#endif
			case .environments:
				#if os(macOS)
					destination = .environments
				#else
					destination = .more
				#endif
			case .settings, .about, .utilities:
				#if os(macOS)
					// The wide Mac window has no page for these: they're in the menu bar.
					destination = .category(browser.category)
				#else
					destination = .more
				#endif
		}
		if browser.sidebarSelection != destination { browser.sidebarSelection = destination }
		if tab == .search, browser.detailSelection != .search { browser.detailSelection = .search }
		// The Events tab opens its own page, not whichever one More had open.
		if tab == .events, destination == .more {
			switch browser.detailSelection {
				case .events?, .event(_)?: break
				default: browser.detailSelection = .events
			}
		}
		// So does the Beta Timelines tab.
		if tab == .betas, destination == .more {
			switch browser.detailSelection {
				case .betas?, .betaTimeline(_)?: break
				default: browser.detailSelection = .betas
			}
		}
		// Settings and About set their own page too. Otherwise the More page still open (Beta Timelines, say)
		// is read as the place being revealed, and it's picked as the recent tab.
		if tab == .settings || tab == .about || tab == .glossary || tab == .leadership || tab == .services || tab == .wallpapers || tab == .environments || tab == .utilities, destination == .more {
			switch tab {
				case .about: browser.detailSelection = .about
				case .glossary: browser.detailSelection = .glossary
				case .leadership:
					switch browser.detailSelection {
						case .leadership?, .leader(_)?: break
						default: browser.detailSelection = .leadership
					}
				case .services:
					switch browser.detailSelection {
						case .services?, .service(_)?: break
						default: browser.detailSelection = .services
					}
				case .wallpapers: browser.detailSelection = .wallpapers
				case .environments:
					switch browser.detailSelection {
						case .environments?, .environment(_)?: break
						default: browser.detailSelection = .environments
					}
				case .utilities: browser.detailSelection = .utilities
				default: browser.detailSelection = .settings
			}
		}
	}
}

// MARK: Narrow windows

#if os(iOS)
	private struct NarrowWindow: View {
		@Environment(\.catalogue) private var catalogue
		@Environment(\.modelContext) private var modelContext
		@Environment(Browser.self) private var browser
		@Environment(SavedLibrary.self) private var library

		var body: some View {
			// Reads the tab and bar here so the bar updates when either changes.
			TabBarHost(
				tab: browser.tab,
				tabs: browser.barTabs,
				browser: browser,
				catalogue: catalogue,
				modelContext: modelContext,
				library: library
			)
			// The tab controller lays out its own safe areas. Inside SwiftUI's, the screen had black bars top and bottom.
			.ignoresSafeArea()
		}
	}
#endif
