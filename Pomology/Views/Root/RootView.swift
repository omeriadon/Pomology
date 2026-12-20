import Defaults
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
				WideWindow(width: 0)
			#else
				GeometryReader { proxy in
					if proxy.size.width >= 670, proxy.size.height >= 500 {
						WideWindow(width: proxy.size.width)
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
			.task {
				showTab(browser.tab)
				ensureDetail()
				browser.remember(browser.location)
				await CloudSync.keepFresh(context: modelContext)
			}
			.onChange(of: browser.location) { old, new in
				// The sidebar picks its page as it changes. Links and the narrow window's menus may not have.
				if old.destination != new.destination {
					ensureDetail()
					revealTab(for: new.destination)
				}
				browser.remember(browser.location)
			}
			.onChange(of: scenePhase) { _, newValue in
				if newValue == .active {
					Task { await CloudSync.nudge(context: modelContext) }
				}
			}
			.onChange(of: browser.tab) { _, newValue in
				showTab(newValue)
			}
			// Back, forward and Go in the menu bar belong to main windows.
			.focusedSceneValue(\.mainCatalogue, catalogue)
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
			case .wallpapers: browser.reveal(.wallpapers)
			case .search: browser.reveal(.search)
			case .more:
				switch browser.detailSelection {
					case .events?, .event(_)?: browser.reveal(.events)
					case .betas?, .betaTimeline(_)?: browser.reveal(.betas)
					case .glossary?, .glossaryTerm(_)?: browser.reveal(.glossary)
					case .wallpapers?: browser.reveal(.wallpapers)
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
			case .wallpapers:
				#if os(macOS)
					destination = .wallpapers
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
		if tab == .settings || tab == .about || tab == .glossary || tab == .wallpapers || tab == .utilities, destination == .more {
			switch tab {
				case .about: browser.detailSelection = .about
				case .glossary: browser.detailSelection = .glossary
				case .wallpapers: browser.detailSelection = .wallpapers
				case .utilities: browser.detailSelection = .utilities
				default: browser.detailSelection = .settings
			}
		}
	}
}

// MARK: Wide windows

private struct WideWindow: View {
	@Environment(Browser.self) private var browser
	@Default(.devicesMode) private var mode
	#if os(iOS)
		@State private var columnVisibility: NavigationSplitViewVisibility = .automatic
	#endif
	/// Only used on iPad, to decide how many columns fit.
	let width: CGFloat

	private var destination: SidebarDestination { browser.sidebarSelection ?? .category(browser.category) }

	/// Table and compare fill the window, beside the sidebar, without the list. So do Events, Beta Timelines and
	/// the Glossary, which are pages of their own.
	private var fillsWindow: Bool {
		switch destination {
			case .category: mode != .list
			case .events, .betas, .glossary, .wallpapers, .search: true
			default: false
		}
	}

	var body: some View {
		columns
			.navigationSplitViewStyle(.balanced)
			.environment(\.isWideWindow, true)
		#if os(macOS)
			// No title in the toolbar: it splits the buttons into groups with a divider between them.
			.toolbar(removing: .title)
		#else
			.onChange(of: width >= 1000, initial: true) { _, isRoomy in
				let target: NavigationSplitViewVisibility = isRoomy ? .all : .doubleColumn
				if columnVisibility != target { columnVisibility = target }
			}
		#endif
	}

	#if os(macOS)
		/// One split view for everything. Switching to another takes seconds, so the list column folds away instead.
		private var columns: some View {
			NavigationSplitView(columnVisibility: .constant(.all)) {
				SidebarColumn()
					.staysOpen(width: SidebarColumn.width)
					.removesSidebarBackground()
					.overlay(alignment: .trailing) { SidebarEdge() }
					.toolbar(removing: .sidebarToggle)
					.toolbar { HistoryButtons() }
			} content: {
				ContentColumn(destination: destination)
					.foldsColumn(fillsWindow, minimumWidth: Self.listWidth)
					.navigationSplitViewColumnWidth(min: Self.listWidth, ideal: 360, max: 460)
			} detail: {
				DetailColumn(destination: destination, showsListColumn: true)
					// With the list folded, this column runs on under the sidebar.
					.padding(.leading, fillsWindow ? SidebarColumn.width : 0)
					// Links swap this column rather than pushing another page onto it.
					.environment(\.replacesDetail, true)
			}
		}

		private static let listWidth: CGFloat = 274
	#else
		/// iPad can't fold the list column, so it swaps to a split view without one.
		@ViewBuilder private var columns: some View {
			if fillsWindow {
				NavigationSplitView(columnVisibility: $columnVisibility) {
					SidebarColumn()
						.toolbar { if isSidebarShown { HistoryButtons() } }
				} detail: {
					DetailColumn(destination: destination, showsListColumn: false)
						.toolbar { if !isSidebarShown { HistoryButtons() } }
						.environment(\.replacesDetail, true)
				}
			} else {
				NavigationSplitView(columnVisibility: $columnVisibility) {
					SidebarColumn()
						.toolbar { if isSidebarShown { HistoryButtons() } }
				} content: {
					ContentColumn(destination: destination)
						.navigationSplitViewColumnWidth(min: 334, ideal: 360, max: 460)
						.toolbar { if !isSidebarShown { HistoryButtons() } }
				} detail: {
					DetailColumn(destination: destination, showsListColumn: true)
						.environment(\.replacesDetail, true)
				}
			}
		}

		/// Back and forward live over the sidebar, and move to the next column when it's hidden.
		private var isSidebarShown: Bool {
			columnVisibility != .doubleColumn && columnVisibility != .detailOnly
		}
	#endif
}

#if os(macOS)
	/// The line between the sidebar and the next column, on displays that aren't Retina. AppKit's line is half a point
	/// wide, which is a whole pixel on Retina but rounds away to nothing at 1x.
	private struct SidebarEdge: View {
		@Environment(\.displayScale) private var displayScale

		var body: some View {
			if displayScale < 2 {
				Rectangle()
					.fill(.separator)
					.frame(width: 1)
					.ignoresSafeArea()
					.allowsHitTesting(false)
					.accessibilityHidden(true)
			}
		}
	}
#endif

private struct SidebarColumn: View {
	// Back and forward have to fit above it. When they don't, the Mac moves them to the next column.
	#if os(macOS)
		static let width: CGFloat = 182
	#else
		static let width: CGFloat = 225
	#endif

	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Environment(SavedLibrary.self) private var library
	#if os(macOS)
		@Environment(\.openWindow) private var openWindow
	#endif

	/// Picks the page beside the list at the same time, so a click draws the window once.
	private var selection: Binding<SidebarDestination?> {
		Binding {
			browser.sidebarSelection
		} set: { destination in
			guard let destination else { return }
			browser.select(destination, in: catalogue, library: library)
		}
	}

	var body: some View {
		PromptList(selection: selection) {
			Section {
				row("Search", .search) { Image(systemName: "magnifyingglass") }
			}
			Section("Devices") {
				ForEach(DeviceCategory.allCases) { category in
					row(category.title, .category(category)) { Image(systemName: category.symbol) }
				}
			}
			Section("Catalogue") {
				row("Software", .software) { Image(systemName: "square.stack.3d.up") }
				row("Chips", .chips) { Image(systemName: "cpu") }
			}
			Section("Accessories") {
				ForEach(Part.Kind.visibleAccessoryKinds(in: catalogue)) { kind in
					row(kind.title, .accessory(kind)) { kind.icon }
				}
			}
			Section("Library") {
				ForEach(CollectionSection.allCases) { section in
					row(section.title, .collection(section)) { Image(systemName: section.symbol) }
				}
			}
			// The Mac has Settings and About in its menu bar, so its More section has only these.
			#if os(macOS)
				Section("More") {
					row("Apple Events", .events) { Image(AppTab.eventsSymbol) }
					row("Beta Timelines", .betas) { Image(systemName: AppTab.betasSymbol) }
					row("Glossary", .glossary) { Image(systemName: "character.book.closed") }
					row("Wallpapers", .wallpapers) { Image(systemName: "photo.on.rectangle.angled") }
					// Utilities live in a window of their own, not in this one.
					Button {
						openWindow(id: "utilities")
					} label: {
						Label {
							Text("Utilities")
						} icon: {
							// The sidebar greys a plain button's icon, unlike its rows'.
							Image(systemName: "wrench.and.screwdriver").foregroundStyle(Color.primary)
						}
						.frame(maxWidth: .infinity, alignment: .leading)
						.contentShape(.rect)
					}
					.buttonStyle(.plain)
				}
			#else
				Section("More") {
					row("More", .more) { Image(systemName: "ellipsis") }
				}
			#endif
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
		#if os(iOS)
			.toolbarTitleView("Pomology")
		#endif
			.navigationSplitViewColumnWidth(Self.width)
	}

	private func row(_ title: String, _ destination: SidebarDestination, @ViewBuilder icon: () -> some View) -> some View {
		SidebarRow(title: title, destination: destination, icon: icon())
			.pickable(destination)
	}
}

/// A sidebar item. The system tints the icons, so the open one sets its colours itself to stay readable on the accent.
private struct SidebarRow<Icon: View>: View {
	@Environment(\.pickedRow) private var pickedRow
	/// The opposite of the window's for the open item.
	@Environment(\.colorScheme) private var scheme
	let title: String
	let destination: SidebarDestination
	let icon: Icon

	var body: some View {
		let ink = pickedRow == AnyHashable(destination) ? AnyShapeStyle(scheme.ink) : AnyShapeStyle(.foreground)
		Label {
			Text(title).foregroundStyle(ink)
		} icon: {
			icon.foregroundStyle(ink)
		}
	}
}

/// Back and forward, which sit above the sidebar.
private struct HistoryButtons: ToolbarContent {
	var body: some ToolbarContent {
		#if os(macOS)
			// Pushes them to the trailing edge of the sidebar.
			ToolbarSpacer(.flexible, placement: .primaryAction)
		#endif
		ToolbarItemGroup(placement: .primaryAction) {
			BackButton()
			ForwardButton()
		}
	}
}

private struct BackButton: View {
	@Environment(Browser.self) private var browser

	var body: some View {
		Button("Back", systemImage: "chevron.backward") { browser.goBack() }
			.disabled(!browser.canGoBack)
	}
}

private struct ForwardButton: View {
	@Environment(Browser.self) private var browser

	var body: some View {
		Button("Forward", systemImage: "chevron.forward") { browser.goForward() }
			.disabled(!browser.canGoForward)
	}
}

/// The list beside the sidebar.
private struct ContentColumn: View {
	@Environment(Browser.self) private var browser
	let destination: SidebarDestination

	var body: some View {
		page
			// Mirrors the list out under the top bar and the glass sidebar beside it, as the page showcase does.
			.backgroundExtensionEffect(isEnabled: Self.extendsUnderSidebar)
	}

	@ViewBuilder private var page: some View {
		@Bindable var browser = browser
		switch destination {
			case let .category(category):
				DeviceCategoryContentColumn(category: category)
			case .software:
				SoftwareView(selection: $browser.detailSelection)
					.holdsToolbarSection()
			case .chips:
				ChipsView(selection: $browser.detailSelection)
					.holdsToolbarSection()
			case let .accessory(kind):
				AccessoryCategoryView(kind: kind, selection: $browser.detailSelection)
					.id(kind)
					.holdsToolbarSection()
			case let .collection(section):
				CollectionView(selection: $browser.detailSelection)
					.toolbarTitleView(section.title)
					.holdsToolbarSection()
			case .events, .betas, .glossary, .wallpapers, .search:
				// Folded away: these pages fill the window.
				Color.clear
			case .more:
				MoreView(selection: $browser.detailSelection)
		}
	}
}

private extension View {
	/// A Mac column with nothing in its part of the toolbar gets the next column's buttons over it. This takes up
	/// that part, so they stay over their own page.
	func holdsToolbarSection() -> some View {
		#if os(macOS)
			toolbar { ToolbarSpacer(.flexible, placement: .primaryAction) }
		#else
			self
		#endif
	}
}

/// The page for what's picked in the list.
private struct DetailColumn: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Environment(SavedLibrary.self) private var library
	let destination: SidebarDestination
	let showsListColumn: Bool

	var body: some View {
		if case let .category(category) = destination {
			DeviceCategoryDetailColumn(category: category, hasListColumn: showsListColumn)
		} else if let selected = browser.detailSelection,
		          browser.isListed(selected, in: destination, catalogue: catalogue, library: library)
		{
			// Keeps its place in the window as the page changes, so the page is updated rather than made again.
			NavigationStack {
				DestinationView(route: selected)
					.navigationDestination(for: Route.self, destination: { DestinationView(route: $0) })
			}
		} else {
			emptyDetail
		}
	}

	@ViewBuilder private var emptyDetail: some View {
		switch destination {
			case let .accessory(kind):
				ContentUnavailableView {
					Label { Text("No \(kind.title) Yet") } icon: { kind.icon }
				}
			case let .collection(section):
				// Bands open in a sheet, so a list of nothing but bands leaves this column empty.
				if library.bands(in: section, of: catalogue).isEmpty {
					ContentUnavailableView(section == .owned ? "No Devices Yet" : "No Bookmarks", systemImage: section.symbol)
				} else {
					ContentUnavailableView("Select an Item", systemImage: "sidebar.left")
				}
			default:
				ContentUnavailableView("Select an Item", systemImage: "sidebar.left")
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

struct DestinationView: View {
	@Environment(\.catalogue) private var catalogue
	let route: Route

	var body: some View {
		switch route {
			case let .device(id):
				if let device = catalogue.device(id) { DeviceView(device: device).showsDeviceForCommands(device) } else { missing }
			case let .part(id):
				if let part = catalogue.parts[id] { PartView(part: part) } else { missing }
			case let .system(id):
				if let system = catalogue.system(id) { SystemView(system: system) } else { missing }
			case .settings:
				SettingsView()
			case .about:
				AboutView()
			case .events:
				EventsView()
			case let .event(id):
				if let event = catalogue.event(id) {
					EventView(event: event)
				} else if let event = catalogue.confirmedEvent(id) {
					ConfirmedEventView(event: event)
				} else if let event = catalogue.upcomingEvent(id) {
					UpcomingEventView(event: event)
				} else {
					missing
				}
			case .betas:
				BetasView()
			case let .betaTimeline(id):
				if let timeline = catalogue.betaTimeline(id) {
					BetaTimelineView(timeline: timeline)
				} else {
					missing
				}
			case .glossary:
				GlossaryView()
			case let .glossaryTerm(id):
				if let term = catalogue.glossaryTerm(id) { GlossaryTermView(term: term) } else { missing }
			case .wallpapers:
				WallpapersView()
			case .search:
				SearchView()
			case .utilities:
				UtilitiesView()
			case let .utility(kind):
				UtilityView(kind: kind)
			case let .kind(kind):
				AccessoryCategoryView(kind: kind)
		}
	}

	private var missing: some View {
		ContentUnavailableView("Not in the Catalogue", systemImage: "questionmark")
	}
}
