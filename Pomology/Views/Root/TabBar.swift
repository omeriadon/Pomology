import SwiftData
import SwiftUI
#if os(iOS)
	import Haze
	import QuartzCore
	import UIKit
#endif

extension AppTab {
	/// Whether the tab is a list of lists in All: each one opens its own part of the tab. Its pin goes on the section's header.
	var hasLists: Bool {
		self == .devices || self == .chips || self == .collection
	}

	/// The name under the tab, and in All.
	var title: String {
		switch self {
			case .devices: String(localized: "Devices")
			case .software: String(localized: "Software")
			case .chips: String(localized: "Chips")
			case let .accessory(kind): kind.title
			case .collection: String(localized: "Collection")
			case .events: String(localized: "Apple Events")
			case .betas: String(localized: "Beta Timelines")
			case .settings: String(localized: "Settings")
			case .about: String(localized: "About")
			case .glossary: String(localized: "Glossary")
			case .leadership: String(localized: "Apple Leadership")
			case .services: String(localized: "Services")
			case .wallpapers: String(localized: "Wallpapers")
			case .environments: String(localized: "Environments")
			case .utilities: String(localized: "Utilities")
			case .search: String(localized: "Search")
		}
	}

	/// Our own symbol, from the asset catalogue rather than the system's.
	static let eventsSymbol = "apple.logo.tvscreen"

	static let betasSymbol = "testtube.2"

	/// `Tools/publish_remote.py` names it too, for the download.
	static let environmentsSymbol = "mountain.2"

	/// `Tools/publish_remote.py` names it too, for the services collection.
	static let servicesSymbol = "play.square.stack"

	@MainActor func symbol(in catalogue: Catalogue) -> String {
		switch self {
			case .devices: CurrentDevice.symbol(in: catalogue)
			case .software: "square.stack.3d.up"
			case .chips: "cpu"
			case let .accessory(kind): kind.symbol
			case .collection: "books.vertical"
			case .events: Self.eventsSymbol
			case .betas: Self.betasSymbol
			case .settings: "gearshape"
			case .about: "info.circle"
			case .glossary: "character.book.closed"
			case .leadership: "person.3"
			case .services: Self.servicesSymbol
			case .wallpapers: "photo.on.rectangle.angled"
			case .environments: Self.environmentsSymbol
			case .utilities: "wrench.and.screwdriver"
			case .search: "house"
		}
	}

	@MainActor @ViewBuilder func icon(in catalogue: Catalogue) -> some View {
		if case let .accessory(kind) = self {
			kind.icon
		} else if self == .events {
			Image(Self.eventsSymbol)
		} else {
			Image(systemName: symbol(in: catalogue))
		}
	}

	#if os(iOS)
		/// The picture for a bar item.
		@MainActor func barImage(in catalogue: Catalogue) -> UIImage? {
			if case let .accessory(kind) = self, kind == .band {
				guard let picture = UIImage(named: Part.Kind.bandPicture) else { return nil }
				// The band picture is much taller than a tab bar icon, so it's drawn at icon height.
				let height: CGFloat = 25
				let size = CGSize(width: picture.size.width * height / picture.size.height, height: height)
				return UIGraphicsImageRenderer(size: size).image { _ in
					picture.draw(in: CGRect(origin: .zero, size: size))
				}.withRenderingMode(.alwaysTemplate)
			}
			let name = symbol(in: catalogue)
			// Our own symbols come from the asset catalogue.
			return self == .events || self == .accessory(.legacy) ? UIImage(named: name) : UIImage(systemName: name)
		}
	#endif
}

@MainActor
extension Part.Kind {
	/// The accessory kinds with something to show: the defaults always, the rest once the catalogue has one.
	static func visibleAccessoryKinds(in catalogue: Catalogue) -> [Part.Kind] {
		accessoryKinds.filter { defaultAccessoryKinds.contains($0) || !catalogue.parts($0).isEmpty }
	}
}

/// A group of rows in All, in the same order as the sidebar.
struct TabSection: Identifiable {
	let title: String
	let tabs: [AppTab]
	var id: String { title }
}

@MainActor
extension AppTab {
	static func sections(in catalogue: Catalogue) -> [TabSection] {
		[
			TabSection(title: "Devices", tabs: [.devices]),
			TabSection(title: "Catalogue", tabs: [.software, .accessory(.legacy)]),
			TabSection(title: "Chips", tabs: [.chips]),
			TabSection(title: "Accessories", tabs: Part.Kind.visibleAccessoryKinds(in: catalogue).map(AppTab.accessory)),
			TabSection(title: "Collection", tabs: [.collection]),
			TabSection(title: "More", tabs: [.events, .betas, .glossary, .leadership, .services, .wallpapers, .environments, .utilities]),
			// Settings and About sit in a section of their own, with no title.
			TabSection(title: "", tabs: [.settings, .about]),
		]
	}
}

/// One tab's screen, in its own navigation stack. Pushed screens stay put when you leave the tab and come back.
struct TabScreen: View {
	@Environment(Browser.self) private var browser
	let tab: AppTab

	var body: some View {
		NavigationStack(path: browser.path(for: tab)) {
			content
				.navigationDestination(for: Route.self, destination: { DestinationView(route: $0) })
		}
		.environment(\.screenScope, tab.identifier)
		// Every page's bottom edge goes under our bar. A safe area bar is what gives the scroll edge effect there. The
		// bar itself is drawn in its own window, so this clear space only makes room and lets touches through.
		.safeAreaBar(edge: .bottom, spacing: 0) {
			Color.clear
				.frame(height: browser.barRoom)
				.allowsHitTesting(false)
		}
		.windowStyle()
	}

	@ViewBuilder private var content: some View {
		switch tab {
			case .devices: DevicesView()
			case .software: SoftwareView()
			case .chips: ChipsView()
			case let .accessory(kind): AccessoryCategoryView(kind: kind)
			case .collection: CollectionView()
			case .events: EventsView()
			case .betas: BetasView()
			case .settings: SettingsView()
			case .about: AboutView()
			case .glossary: GlossaryView()
			case .leadership: LeadershipView()
			case .services: ServicesView()
			case .wallpapers: WallpapersView()
			case .environments: EnvironmentsView()
			case .utilities: UtilitiesView()
			case .search: SearchView()
		}
	}
}

#if os(iOS)
	/// The compact window's pages and tab bar. The pages are a `UITabBarController`'s, which gives them their safe areas,
	/// but its own bar is hidden and the room for a bar is added back by hand. `LensTabBar` is drawn instead, in its own
	/// window so the All sheet can slide up under it.
	struct TabBarHost: UIViewControllerRepresentable {
		let tab: AppTab
		let tabs: [AppTab]
		let browser: Browser
		let catalogue: Catalogue
		let modelContext: ModelContext
		let library: SavedLibrary

		func makeCoordinator() -> TabBarCoordinator {
			TabBarCoordinator(browser: browser, catalogue: catalogue, modelContext: modelContext, library: library)
		}

		func makeUIViewController(context: Context) -> UITabBarController {
			let controller = TabController()
			controller.delegate = context.coordinator
			context.coordinator.attach(to: controller)
			context.coordinator.updateBar()
			return controller
		}

		/// Runs when `tab` or `tabs` changes.
		func updateUIViewController(_: UITabBarController, context: Context) {
			// A download swaps in a new catalogue, and the first launch starts with an empty one.
			context.coordinator.catalogue = catalogue
			context.coordinator.updateBar()
		}

		static func dismantleUIViewController(_: UITabBarController, coordinator: TabBarCoordinator) {
			coordinator.tearDown()
		}
	}

	@MainActor final class TabBarCoordinator: NSObject, UITabBarControllerDelegate, UIAdaptivePresentationControllerDelegate, UIGestureRecognizerDelegate {
		static let allIdentifier = "all"

		/// Sees touches on the tab controller's view without taking any, so the bar can find the scroll view being dragged.
		private var scrollWatch: UIPanGestureRecognizer?
		/// The vertical scroll view the bar follows, and where it was last seen. Only one is watched at a time.
		private weak var followed: UIScrollView?
		private var followObservation: NSKeyValueObservation?
		private var followedOffset: CGFloat = 0
		/// The tab the bar was last shown for, so a new tab starts with the bar open.
		private var shownTab: AppTab?

		let browser: Browser
		var catalogue: Catalogue
		let modelContext: ModelContext
		let library: SavedLibrary
		private var tabsByIdentifier: [String: UITab] = [:]
		private weak var tabController: TabController?
		/// Holds the system's own bar, below the pages. It's never seen, but UIKit still treats the bar as there.
		private var lowerWindow: UIWindow?
		/// Holds our bar above the pages and their sheets, so the All sheet slides up under it.
		private var barWindow: PassthroughWindow?
		/// Holds the bar, and slides it off the bottom of the screen and back.
		private let barHolder = PassthroughView()
		private let bar = LensTabBar()
		private weak var barScene: UIScene?
		/// The All sheet, from when it's asked for until it starts to leave.
		private var panel: UIViewController?
		private weak var leavingPanel: UIViewController?
		private var hasRestoredPanel = false
		/// How far the All button's chevron has turned: 0 points up, 1 points down.
		private var chevronTurn: CGFloat = 0
		private var chevronGoal: CGFloat = 0
		/// How far the All button has faded to grey for Customise: 0 on, 1 off.
		private var chevronOff: CGFloat = 0
		private var chevronOffGoal: CGFloat = 0
		private var chevronLink: CADisplayLink?
		var isPanelOpen: Bool { panel != nil }

		/// Whether the bar may condense. It doesn't under the All sheet, or on Search's home hub, which is Search with nothing typed.
		private var mayCondense: Bool {
			let typed = browser.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
			let onHub = browser.tab == .search && typed.isEmpty
			return !isPanelOpen && !onHub
		}

		init(browser: Browser, catalogue: Catalogue, modelContext: ModelContext, library: SavedLibrary) {
			self.browser = browser
			self.catalogue = catalogue
			self.modelContext = modelContext
			self.library = library
			super.init()
			bar.onSelect = { [weak self] in self?.picked($0) }
			// Touching the bar opens it back up, and it stays open until the page is scrolled down again.
			bar.onTouchDown = { [weak self] in self?.bar.setCondensed(false, animated: true) }
		}

		/// Reuses the tabs already there, so their pages and scroll positions survive a change.
		private func tabs(for shown: [AppTab]) -> [UITab] {
			var current: [String: UITab] = [:]
			let tabs = shown.map { appTab -> UITab in
				let tab = tabsByIdentifier[appTab.identifier] ?? makeTab(appTab)
				current[appTab.identifier] = tab
				return tab
			}
			tabsByIdentifier = current
			return tabs
		}

		private func makeTab(_ appTab: AppTab) -> UITab {
			UITab(title: appTab.title, image: appTab.barImage(in: catalogue), identifier: appTab.identifier) { [unowned self] _ in
				makePage(for: appTab)
			}
		}

		/// A page can belong to only one tab, so UIKit gets a new one each time it asks for a tab's page.
		private func makePage(for appTab: AppTab) -> UIViewController {
			let screen = TabScreen(tab: appTab)
				.environment(browser)
				.environment(\.catalogue, catalogue)
				.environment(\.modelContext, modelContext)
				.environment(library)
			return UIHostingController(rootView: screen)
		}

		/// A button on the bar was picked. All opens and closes its sheet, and in Customise a tab is picked to edit.
		private func picked(_ identifier: String) {
			guard let controller = tabController else { return }
			let chosen = AppTab(identifier: identifier)
			if isPanelOpen, browser.customisesAll {
				// All and Search are off until it's done.
				guard let chosen, let slot = browser.barTabs.firstIndex(of: chosen) else { return }
				browser.editingSlot = slot
				browser.editingTab = chosen
				return
			}
			if isPanelOpen {
				if let chosen {
					browser.tab = chosen
					dismissPanel()
					updateBar()
				} else {
					closePanel()
				}
				return
			}
			// Another screen's own sheet is modal, so the bar waits until it's going. One on its way out, or no longer on
			// screen, can't hold up a tab. All has a sheet of its own to show, so it waits.
			if let presented = controller.presentedViewController, presented !== leavingPanel {
				let isLeaving = presented.isBeingDismissed || presented.viewIfLoaded?.window == nil
				guard isLeaving, chosen != nil else { return }
			}
			guard let chosen else {
				openPanel(animated: true)
				updateBar()
				return
			}
			if browser.tab == chosen {
				reselect(chosen)
			} else {
				browser.tab = chosen
				updateBar()
			}
		}

		/// Picking the open tab goes back to its first page, then to the top of it, as the system's bar does.
		/// On Search it then starts typing.
		private func reselect(_ tab: AppTab) {
			if !browser.path(for: tab).wrappedValue.isEmpty {
				browser.path(for: tab).wrappedValue = []
				return
			}
			if let page = tabController?.selectedViewController?.viewIfLoaded, let list = Self.scrollView(in: page) {
				list.setContentOffset(CGPoint(x: list.contentOffset.x, y: -list.adjustedContentInset.top), animated: true)
			}
			if tab == .search { browser.searchFocusRequests += 1 }
		}

		/// The first scroll view that goes up and down.
		private static func scrollView(in view: UIView) -> UIScrollView? {
			if let scroll = view as? UIScrollView, scroll.contentSize.height > scroll.contentSize.width { return scroll }
			for child in view.subviews where !child.isHidden {
				if let found = scrollView(in: child) { return found }
			}
			return nil
		}

		func attach(to controller: TabController) {
			tabController = controller
			controller.onLayout = { [weak self] in
				self?.installBar()
				self?.restorePanel()
			}
			watchBar()
			watchSearch()
		}

		/// Keeps the bar in step with Customise and the pins, which SwiftUI doesn't pass to the host.
		private func watchBar() {
			withObservationTracking {
				_ = browser.customisesAll
				_ = browser.editingTab
				_ = browser.barTabs
				_ = browser.tab
			} onChange: { [weak self] in
				Task { @MainActor [weak self] in
					self?.updateBar()
					self?.watchBar()
				}
			}
		}

		/// Typing only changes whether the bar may condense, so it doesn't rebuild the bar on every letter.
		private func watchSearch() {
			withObservationTracking {
				_ = browser.searchText
			} onChange: { [weak self] in
				Task { @MainActor [weak self] in
					guard let self else { return }
					if !mayCondense { bar.setCondensed(false, animated: true) }
					watchSearch()
				}
			}
		}

		/// Brings the pages and the bar in line with the pins, the recent tab, the open tab, All and Customise.
		func updateBar() {
			guard let controller = tabController else { return }
			// Every page needs a tab, even one that isn't on the bar, such as a tab opened from All. The bar draws only
			// `barTabs`; the extra tab just holds its page, and the system's bar stays hidden.
			var shown = [AppTab.search] + browser.barTabs
			if !shown.contains(browser.tab) { shown.append(browser.tab) }
			if controller.tabs.map(\.identifier) != shown.map(\.identifier) {
				controller.setTabs(tabs(for: shown), animated: false)
			}
			if let open = controller.tab(forIdentifier: browser.tab.identifier), controller.selectedTab !== open {
				controller.selectedTab = open
			}
			disconnectSystemBar(of: controller)

			if shownTab != browser.tab {
				shownTab = browser.tab
				bar.setCondensed(false, animated: true)
			}
			// Under the All sheet, or on Search's home hub, the bar stays open.
			if !mayCondense { bar.setCondensed(false, animated: true) }

			let isEditing = isPanelOpen && browser.customisesAll
			// All shows it's open with its chevron, so no tab is selected under its sheet.
			let selected: String? = if isEditing {
				browser.editingTab?.identifier
			} else if isPanelOpen {
				nil
			} else {
				browser.tab.identifier
			}
			bar.update(
				leading: item(for: .search, isEnabled: !isEditing),
				middle: browser.barTabs.map { item(for: $0) },
				trailing: LensTabBarItem(id: Self.allIdentifier, title: "All", image: chevronImage(), isEnabled: !isEditing),
				selected: selected,
				animated: true
			)
			fadeChevron(off: isEditing)
		}

		private func item(for tab: AppTab, isEnabled: Bool = true) -> LensTabBarItem {
			LensTabBarItem(id: tab.identifier, title: tab.title, image: tab.barImage(in: catalogue), isEnabled: isEnabled)
		}

		func tearDown() {
			tabController?.onLayout = nil
			dismissPanel()
			chevronLink?.invalidate()
			chevronLink = nil
			if let scrollWatch { scrollWatch.view?.removeGestureRecognizer(scrollWatch) }
			scrollWatch = nil
			followObservation = nil
			if let barScene { TabBarCovers.shared.watch(barScene, changed: nil) }
			barHolder.removeFromSuperview()
			lowerWindow?.isHidden = true
			lowerWindow = nil
			barWindow?.isHidden = true
			barWindow = nil
		}

		/// Hides the system's bar, puts ours in a window above the pages and their sheets, and keeps it at the bottom as the
		/// layout changes. Sheets that should hide it, such as a page's own, slide it off through `TabBarCovers`.
		private func installBar() {
			guard let controller = tabController, let window = controller.view.window, let scene = window.windowScene else { return }
			disconnectSystemBar(of: controller)
			if barWindow == nil {
				let overlay = PassthroughWindow(windowScene: scene)
				overlay.windowLevel = .normal + 1
				overlay.backgroundColor = .clear
				let root = UIViewController()
				root.view.backgroundColor = .clear
				overlay.rootViewController = root
				overlay.isHidden = false
				barWindow = overlay
				barScene = scene
				root.view.addSubview(barHolder)
				barHolder.addSubview(bar)
				TabBarCovers.shared.watch(scene) { [weak self] in self?.slideBar(down: $0) }
				// A sheet can be up before the bar is, as on the first launch.
				isBarDown = TabBarCovers.shared.isCovered(scene)
				if isBarDown { barHolder.transform = downTransform }
			}
			guard let overlay = barWindow, let host = overlay.rootViewController?.view else { return }
			overlay.frame = window.bounds
			// The controller keeps adding its pages, so the bar is brought back to the front each time.
			host.bringSubviewToFront(barHolder)
			// Not its frame, which means nothing while it's slid down.
			barHolder.bounds = CGRect(origin: .zero, size: host.bounds.size)
			barHolder.center = CGPoint(x: host.bounds.midX, y: host.bounds.midY)
			watchScreenTouches(in: controller.view)
			// Where the system floats its own bar.
			let safe = window.safeAreaInsets
			// The same gap below as at the sides, so the bar sits evenly in the screen.
			bottomMargin = 16
			let left = max(safe.left, 24)
			let right = max(safe.right, 24)
			let barTop = host.bounds.height - bottomMargin - LensTabBar.height
			bar.frame = CGRect(x: left, y: barTop, width: host.bounds.width - left - right, height: LensTabBar.height)
			makeRoom(above: barTop, for: controller)
		}

		/// One pan over the tab controller's view, which cancels nothing. A drag that starts on a page's scroll view makes
		/// that the one the bar follows, so no screen or list has to report its scrolling. Watching the controller's view
		/// rather than the window keeps menus, popovers and sheets out of reach.
		private func watchScreenTouches(in view: UIView) {
			guard scrollWatch == nil else { return }
			let pan = UIPanGestureRecognizer(target: self, action: #selector(screenTouched(_:)))
			pan.cancelsTouchesInView = false
			pan.delegate = self
			view.addGestureRecognizer(pan)
			scrollWatch = pan
		}

		@objc private func screenTouched(_ pan: UIPanGestureRecognizer) {
			guard pan.state == .began,
			      let root = pan.view,
			      let page = tabController?.selectedViewController?.viewIfLoaded
			else { return }
			var view = root.hitTest(pan.location(in: root), with: nil)
			var found: UIScrollView?
			while let current = view {
				if Self.isMenuView(current) { return }
				// A carousel scrolls sideways and doesn't fill its height, so the bar follows the one that goes up and down.
				if found == nil, let scroll = current as? UIScrollView, scroll.contentSize.height > scroll.bounds.height + 1 {
					found = scroll
				}
				if current === page {
					if let found { follow(found) }
					return
				}
				view = current.superview
			}
		}

		private static func isMenuView(_ view: UIView) -> Bool {
			let name = String(describing: type(of: view))
			return name.contains("ContextMenu") || name.contains("EditMenu")
		}

		private func follow(_ scroll: UIScrollView) {
			guard scroll !== followed else { return }
			followed = scroll
			followedOffset = scroll.contentOffset.y
			followObservation = scroll.observe(\.contentOffset, options: [.new]) { [weak self] observed, _ in
				MainActor.assumeIsolated { self?.scrolled(to: observed.contentOffset.y) }
			}
		}

		/// Condenses the bar once the page is scrolled down past its top, and opens it again on the way up or back at
		/// the top. The bar is only touched when its state changes, so scrolling costs one comparison a frame.
		private func scrolled(to offset: CGFloat) {
			guard let scroll = followed else { return }
			let previous = followedOffset
			followedOffset = offset
			let top = -scroll.adjustedContentInset.top
			if offset <= top + 8 || offset < previous - 0.5 || !mayCondense {
				bar.setCondensed(false, animated: true)
			} else if offset > previous + 0.5, offset > top + 40 {
				bar.setCondensed(true, animated: true)
			}
		}

		func gestureRecognizer(_: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith _: UIGestureRecognizer) -> Bool {
			true
		}

		/// Pages get the room a bar would take, measured to the top of ours. The system's bar counts for what it takes up
		/// already, so only the rest of the room is added here.
		private func makeRoom(above barTop: CGFloat, for controller: UITabBarController) {
			guard let view = controller.viewIfLoaded else { return }
			let base = view.safeAreaInsets.bottom
			let room = max(view.bounds.height - barTop - base, 0)
			// UIKit's padding is left at zero. The room is given to SwiftUI instead, as a bottom safe area bar on each page.
			if controller.additionalSafeAreaInsets.bottom != 0 { controller.additionalSafeAreaInsets.bottom = 0 }
			if abs(browser.barRoom - room) > 0.5 { browser.barRoom = room }
		}

		/// The system's own bar is moved into a window below the pages, where it's still a live, visible bar to UIKit, so the
		/// pages keep their scroll edge under it. It's made transparent and takes no touches. Ours is drawn in the window above.
		/// Its room is given back by SwiftUI, through `barRoom`.
		private func disconnectSystemBar(of controller: UITabBarController) {
			if controller.isTabBarHidden { controller.setTabBarHidden(false, animated: false) }
			guard let scene = controller.view.window?.windowScene else { return }
			if lowerWindow == nil {
				let lower = UIWindow(windowScene: scene)
				lower.windowLevel = .normal - 1
				lower.backgroundColor = .clear
				lower.rootViewController = UIViewController()
				lower.isHidden = false
				lowerWindow = lower
			}
			guard let root = lowerWindow?.rootViewController?.view else { return }
			let systemBar = controller.tabBar
			if systemBar.superview !== root {
				root.addSubview(systemBar)
			}
			systemBar.isHidden = false
			systemBar.alpha = 0
			systemBar.isUserInteractionEnabled = false
			systemBar.accessibilityElementsHidden = true
		}

		/// Only code changes tabs, and it sets `browser.tab` first. Anything else comes from the system's bar.
		func tabBarController(_: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
			tab.identifier == browser.tab.identifier
		}

		private var isBarDown = false
		private var bottomMargin: CGFloat = 21

		/// Far enough that a lifted lens above the bar goes too.
		private var downTransform: CGAffineTransform {
			CGAffineTransform(translationX: 0, y: LensTabBar.height + bottomMargin + 40)
		}

		/// Takes the bar off the bottom of the screen while a sheet is up, and brings it back as the sheet leaves.
		private func slideBar(down: Bool) {
			guard barHolder.superview != nil, isBarDown != down else { return }
			isBarDown = down
			// This is called while the sheet is still being put together, when UIKit drops any animation and jumps to its end.
			DispatchQueue.main.async { [weak self] in
				guard let self, isBarDown == down else { return }
				if down { slideDown() } else { slideUp() }
			}
		}

		private func slideUp() {
			UIView.animate(springDuration: 0.45, bounce: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
				barHolder.transform = .identity
			}
		}

		/// Sets off gently, so it's in sight for about as long as it is on the way up.
		private func slideDown() {
			UIView.animate(withDuration: 0.55, delay: 0, options: [.curveEaseInOut, .beginFromCurrentState, .allowUserInteraction]) {
				self.barHolder.transform = self.downTransform
			}
		}

		/// Puts the All sheet back up if it was up when the app was quit.
		private func restorePanel() {
			guard !hasRestoredPanel, tabController?.view.window != nil else { return }
			hasRestoredPanel = true
			guard browser.showsAll else { return }
			Task {
				openPanel(animated: false)
				updateBar()
			}
		}

		private func openPanel(animated: Bool) {
			guard let controller = tabController, panel == nil else { return }
			// The system's bar is hidden, so its frame means nothing. Ours stands as high above the home indicator.
			let barHeight = LensTabBar.height + bottomMargin - (controller.view.window?.safeAreaInsets.bottom ?? 0)
			let content = AllPanel(bottomSpace: max(barHeight, 49) + 8, close: { [weak self] in self?.closePanel() })
				.environment(browser)
				.environment(\.catalogue, catalogue)
			let host = UIHostingController(rootView: content)
			if let sheet = host.sheetPresentationController {
				sheet.detents = [.large()]
				sheet.prefersGrabberVisible = false
				sheet.preferredCornerRadius = 44 / 2 + 16
				// Keeps the sheet glass even though it's large.
				sheet.backgroundEffect = UIGlassEffect(style: .clear)
			}
			host.presentationController?.delegate = self
			panel = host
			browser.showsAll = true
			turnChevron(down: true)

			// The last sheet may still be on its way down.
			if let leaving = controller.presentedViewController, leaving === leavingPanel, let coordinator = leaving.transitionCoordinator {
				coordinator.animate(alongsideTransition: nil) { [weak self] _ in
					guard self?.panel === host else { return }
					self?.present(host, from: controller, animated: animated)
				}
			} else {
				present(host, from: controller, animated: animated)
			}
		}

		/// UIKit ignores a sheet when another is already up. The bar would then act as if All were open, and in
		/// Customise it would turn down every tab, so All is closed again.
		private func present(_ host: UIViewController, from controller: UIViewController, animated: Bool) {
			controller.present(host, animated: animated)
			guard host.presentingViewController == nil else { return }
			forgetPanel()
			updateBar()
		}

		/// Closes the sheet and selects the tab for the page that's showing, or the one just picked from All.
		func closePanel() {
			guard isPanelOpen else { return }
			dismissPanel()
			updateBar()
		}

		private func dismissPanel() {
			guard let host = panel else { return }
			forgetPanel()
			host.dismiss(animated: true)
		}

		private func forgetPanel() {
			leavingPanel = panel
			panel = nil
			browser.showsAll = false
			browser.customisesAll = false
			turnChevron(down: false)
		}

		/// Flips the All tab's chevron. UIKit swaps a tab's image without animating, so each frame is its own image.
		private func turnChevron(down: Bool) {
			chevronGoal = down ? 1 : 0
			if UIAccessibility.isReduceMotionEnabled {
				chevronTurn = chevronGoal
				bar.setImage(chevronImage(), for: Self.allIdentifier)
			} else {
				startChevronLink()
			}
		}

		/// Fades the All tab's chevron to grey, or back, on the same timing as the turn.
		private func fadeChevron(off: Bool) {
			chevronOffGoal = off ? 1 : 0
			if UIAccessibility.isReduceMotionEnabled {
				chevronOff = chevronOffGoal
				bar.setImage(chevronImage(), for: Self.allIdentifier)
			} else {
				startChevronLink()
			}
		}

		private func startChevronLink() {
			guard chevronLink == nil, chevronTurn != chevronGoal || chevronOff != chevronOffGoal else { return }
			let link = CADisplayLink(target: self, selector: #selector(stepChevron(_:)))
			link.add(to: .main, forMode: .common)
			chevronLink = link
		}

		@objc private func stepChevron(_ link: CADisplayLink) {
			let step = min(link.targetTimestamp - link.timestamp, 1.0 / 30) / 0.3
			chevronTurn = Self.move(chevronTurn, toward: chevronGoal, by: step)
			chevronOff = Self.move(chevronOff, toward: chevronOffGoal, by: step)
			bar.setImage(chevronImage(), for: Self.allIdentifier)
			if chevronTurn == chevronGoal, chevronOff == chevronOffGoal {
				link.invalidate()
				chevronLink = nil
			}
		}

		private static func move(_ value: CGFloat, toward goal: CGFloat, by step: CGFloat) -> CGFloat {
			goal > value ? min(value + step, goal) : max(value - step, goal)
		}

		/// The chevron as far as it has turned, easing in and out. It's faint grey while All is off.
		private func chevronImage() -> UIImage {
			let eased = chevronTurn * chevronTurn * (3 - 2 * chevronTurn)
			let size = CGSize(width: 55, height: 55)
			// A smaller chevron, centred in the disc.
			let centre: CGFloat = size.width / 2
			let half: CGFloat = 11.75
			let reach: CGFloat = 5.9 * (1 - 2 * eased)
			// Sits a little higher when pointing up and lower when pointing down, so it looks centred.
			let lift: CGFloat = 1.5 * (1 - 2 * eased)
			let mid = centre - lift
			let off = chevronOff
			// The disc fades in with the chevron's turn, and the chevron is cut out of it.
			let disc = eased * (1 - off)
			let image = UIGraphicsImageRenderer(size: size).image { context in
				let cg = context.cgContext
				if disc > 0 {
					UIColor.label.withAlphaComponent(disc).setFill()
					UIBezierPath(ovalIn: CGRect(origin: .zero, size: size)).fill()
				}
				let path = UIBezierPath()
				path.move(to: CGPoint(x: centre - half, y: mid + reach))
				path.addLine(to: CGPoint(x: centre, y: mid - reach))
				path.addLine(to: CGPoint(x: centre + half, y: mid + reach))
				path.lineWidth = 3
				path.lineCapStyle = .round
				path.lineJoinStyle = .round
				// Clearing removes the disc under the chevron; the chevron itself fades in where the disc has gone.
				cg.saveGState()
				cg.setBlendMode(.clear)
				cg.setAlpha(disc)
				path.stroke()
				cg.restoreGState()
				UIColor.label.withAlphaComponent((1 - disc) * (1 - 0.6 * off)).setStroke()
				path.stroke()
			}
			return image.withRenderingMode(.alwaysOriginal)
		}

		/// Customise stops the sheet being swiped away, so a change can't be dropped by accident.
		func presentationControllerShouldDismiss(_: UIPresentationController) -> Bool {
			!browser.customisesAll
		}

		/// Swiping the sheet down selects the page's tab as soon as the finger lifts, not when the sheet has gone.
		func presentationControllerWillDismiss(_ presentationController: UIPresentationController) {
			presentationController.presentedViewController.transitionCoordinator?.notifyWhenInteractionChanges { [weak self] context in
				if !context.isCancelled { self?.finishSwipe() }
			}
		}

		func presentationControllerDidDismiss(_: UIPresentationController) {
			finishSwipe()
		}

		private func finishSwipe() {
			guard isPanelOpen else { return }
			forgetPanel()
			updateBar()
		}

		/// Switching tabs blurs from the old page to the new one.
		func tabBarController(_: UITabBarController, animationControllerForTransitionFrom _: UIViewController, to _: UIViewController) -> UIViewControllerAnimatedTransitioning? {
			TabFadeTransition()
		}
	}

	/// Lets touches through to the pages and sheets under the bar, except where the bar itself is touched.
	final class PassthroughWindow: UIWindow {
		override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
			guard let hitView = super.hitTest(point, with: event) else { return nil }
			return hitView === rootViewController?.view ? nil : hitView
		}
	}

	/// Takes no touches itself, only its subviews do.
	final class PassthroughView: UIView {
		override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
			let hitView = super.hitTest(point, with: event)
			return hitView === self ? nil : hitView
		}
	}

	/// The tab bar controller. It says when its layout changes, so the lifted bar can be kept in place.
	final class TabController: UITabBarController {
		var onLayout: (() -> Void)?

		override func viewDidLayoutSubviews() {
			super.viewDidLayoutSubviews()
			onLayout?()
		}
	}

	/// Cross-fades two tabs' pages while a blur over both swells and clears.
	final class TabFadeTransition: NSObject, UIViewControllerAnimatedTransitioning {
		private let duration: TimeInterval = 0.24
		private let radius: CGFloat = 3

		func transitionDuration(using _: UIViewControllerContextTransitioning?) -> TimeInterval {
			duration
		}

		func animateTransition(using transitionContext: UIViewControllerContextTransitioning) {
			guard
				let fromView = transitionContext.viewController(forKey: .from)?.view,
				let toController = transitionContext.viewController(forKey: .to),
				let toView = toController.view
			else {
				transitionContext.completeTransition(!transitionContext.transitionWasCancelled)
				return
			}
			// The pages fade inside the container, and the blur goes over the two of them together.
			let container = transitionContext.containerView
			let background = container.backgroundColor
			container.backgroundColor = .systemBackground
			toView.frame = transitionContext.finalFrame(for: toController)
			toView.alpha = 0
			container.addSubview(toView)
			blur(container.layer)

			UIView.animate(withDuration: duration, delay: 0, options: .curveEaseInOut) {
				fromView.alpha = 0
				toView.alpha = 1
			} completion: { _ in
				container.layer.removeAnimation(forKey: "blur")
				container.layer.filters = nil
				container.backgroundColor = background
				fromView.alpha = 1
				transitionContext.completeTransition(!transitionContext.transitionWasCancelled)
			}
		}

		/// Animates the radius of a blur on the layer, from sharp to blurred and back. Core Animation's filter isn't
		/// public API, but nothing public can animate a radius here. Without it, the pages just cross-fade.
		private func blur(_ layer: CALayer) {
			let selector = NSSelectorFromString("filterWithType:")
			guard
				let filterClass = NSClassFromString("CAFilter") as? NSObject.Type,
				let filter = filterClass.perform(selector, with: "gaussianBlur")?.takeUnretainedValue() as? NSObject
			else { return }
			filter.setValue("gaussianBlur", forKey: "name")
			filter.setValue(0, forKey: "inputRadius")
			// Keeps the edges solid rather than fading to clear.
			filter.setValue(true, forKey: "inputNormalizeEdges")
			layer.filters = [filter]

			let animation = CAKeyframeAnimation(keyPath: "filters.gaussianBlur.inputRadius")
			// The fade gets going first, then the blur.
			animation.values = [0, 0, radius, 0]
			animation.keyTimes = [0, 0.1, 0.5, 1]
			animation.timingFunctions = [
				CAMediaTimingFunction(name: .linear),
				CAMediaTimingFunction(name: .easeIn),
				CAMediaTimingFunction(name: .easeOut),
			]
			animation.duration = duration
			layer.add(animation, forKey: "blur")
		}
	}

	/// The All sheet's own top bar: Customise (or Done) on the left, Close on the right.
	///
	/// Customise and Done are two separate buttons in one glass container, so the glass morphs from one to the other.
	private struct PanelBar: View {
		@Environment(Browser.self) private var browser
		@Namespace private var glass
		let close: () -> Void

		var body: some View {
			let isCustomising = browser.customisesAll
			HStack {
				GlassEffectContainer(spacing: 8) {
					if isCustomising {
						PanelButton(title: "Done", symbol: "checkmark", isFilled: true) {
							withAnimation(.smooth(duration: 0.3)) { browser.customisesAll = false }
						}
						.glassEffectID("toggle", in: glass)
					} else {
						PanelButton(title: "Customise", symbol: "pencil", isFilled: false) {
							withAnimation(.smooth(duration: 0.3)) { browser.customisesAll = true }
						}
						.glassEffectID("toggle", in: glass)
					}
				}
				Spacer()
				PanelButton(title: "Close", symbol: "xmark", isFilled: false, action: close)
			}
			.padding(16)
		}
	}

	/// Every screen in one list, in the glass sheet under the tab bar. Tap a screen to open it. Customise swaps the
	/// list for a hint: tap a tab in the bar to edit it.
	private struct AllPanel: View {
		@Environment(Browser.self) private var browser
		/// Room for the tab bar at the end of the list.
		let bottomSpace: CGFloat
		let close: () -> Void

		var body: some View {
			let isCustomising = browser.customisesAll
			Group {
				if isCustomising {
					Text("Tap a tab below to edit it.")
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.center)
						.frame(maxWidth: .infinity, maxHeight: .infinity)
						.padding(.bottom, bottomSpace)
						.opacity(browser.editingTab == nil ? 1 : 0)
						.transition(.opacity)
				} else {
					AllPanelList(bottomSpace: bottomSpace, close: close)
						.transition(.opacity)
				}
			}
			.animation(.smooth(duration: 0.18), value: isCustomising)
			.overlay {
				if let slot = browser.editingSlot {
					TabEditor(slot: slot, bottomSpace: bottomSpace)
						.transition(.opacity)
				}
			}
			.animation(.smooth(duration: 0.3), value: browser.editingTab)
			.safeAreaBar(edge: .top, spacing: 0) {
				PanelBar(close: close)
			}
			.overlay(alignment: .bottom) {
				// Blurs the rows as they pass under the tab bar, fading in towards it.
				HazeEffect(
					maskProvider: LinearGradientMaskProvider(
						startPoint: .top,
						endPoint: .bottom,
						startOpacity: 0,
						endOpacity: 1
					),
					maxBlurRadius: 6,
					scale: 0.25
				)
				.frame(height: bottomSpace + 24)
				.ignoresSafeArea(edges: .bottom)
				.allowsHitTesting(false)
				.accessibilityHidden(true)
			}
			.windowStyle()
		}
	}

	private struct AllPanelList: View {
		@Environment(\.catalogue) private var catalogue
		@Environment(Browser.self) private var browser
		let bottomSpace: CGFloat
		let close: () -> Void

		var body: some View {
			List {
				#if DEBUG
					AllPanelDebugSection(close: close)
				#endif
				// The recent tabs come first, so they're quick to get back to.
				Section {
					ForEach(browser.recentItems) { item in
						AllPanelRow(item: item, close: close)
							.listRowBackground(Rectangle().fill(.ultraThinMaterial))
					}
				} header: {
					Text("Recent")
				}
				ForEach(AppTab.sections(in: catalogue)) { section in
					Section {
						ForEach(section.tabs) { tab in
							AllPanelTabRows(tab: tab, close: close)
								.listRowBackground(Rectangle().fill(.ultraThinMaterial))
						}
					} header: {
						if !section.title.isEmpty {
							AllPanelSectionHeader(section: section)
						}
					}
				}
			}
			.scrollContentBackground(.hidden)
			.scrollEdgeEffectStyle(.soft, for: .all)
			.contentMargins(.bottom, bottomSpace + 20, for: .scrollContent)
		}
	}

	#if DEBUG
		private struct AllPanelDebugSection: View {
			@Environment(Browser.self) private var browser
			let close: () -> Void

			var body: some View {
				Section {
					TuningPanelButton(action: close)
						.listRowBackground(Rectangle().fill(.ultraThinMaterial))
					ForEach(DebugScreen.allCases) { screen in
						Button {
							close()
							browser.path(for: browser.tab).wrappedValue.append(.debug(screen))
						} label: {
							Label(screen.title, systemImage: screen.symbol)
								.frame(maxWidth: .infinity, alignment: .leading)
								.contentShape(.rect)
						}
						.buttonStyle(.plain)
						.listRowBackground(Rectangle().fill(.ultraThinMaterial))
					}
				} header: {
					Text("Debug")
						.monospaced()
				}
			}
		}
	#endif

	/// A list of lists shows the pin in its header, since its rows are what's listed underneath.
	private struct AllPanelSectionHeader: View {
		@Environment(Browser.self) private var browser
		let section: TabSection

		var body: some View {
			let showsPin = section.tabs.count == 1 && section.tabs[0].hasLists && browser.pinnedTabs.contains(section.tabs[0])
			HStack(spacing: 4) {
				Text(section.title)
				if showsPin {
					Image(systemName: "pin.fill")
						.imageScale(.small)
						.transition(.opacity)
				}
			}
			.monospaced()
			.animation(.smooth(duration: 0.3), value: showsPin)
		}
	}

	/// A tab's row, or for a tab that's a list of lists, a row for each list.
	private struct AllPanelTabRows: View {
		@Environment(\.catalogue) private var catalogue
		let tab: AppTab
		let close: () -> Void

		private var items: [RecentItem] {
			switch tab {
				case .collection: CollectionSection.allCases.map { .collection($0) }
				case .devices: DeviceCategory.allCases.map { .devices($0) }
				case .chips: Part.Kind.chipKinds.filter { !catalogue.parts($0).isEmpty }.map { .chips($0) }
				default: [.tab(tab)]
			}
		}

		var body: some View {
			ForEach(items) { item in
				AllPanelRow(item: item, close: close)
			}
		}
	}

	/// One row: a tab, or one list in a tab.
	private struct AllPanelRow: View {
		@Environment(\.catalogue) private var catalogue
		@Environment(Browser.self) private var browser
		let item: RecentItem
		let close: () -> Void

		private var isPinned: Bool {
			if case let .tab(tab) = item { browser.pinnedTabs.contains(tab) } else { false }
		}

		var body: some View {
			Button {
				open()
				close()
			} label: {
				HStack {
					label
					Spacer()
					if isPinned {
						Image(systemName: "pin.fill")
							.foregroundStyle(.secondary)
					}
				}
				.contentShape(.rect)
			}
			.buttonStyle(.plain)
		}

		@ViewBuilder private var label: some View {
			switch item {
				case let .tab(tab):
					Label {
						Text(tab.title)
					} icon: {
						tab.icon(in: catalogue)
					}
				case let .devices(category): Label(category.title, systemImage: category.symbol)
				case let .chips(kind): Label(kind.title, systemImage: kind.symbol)
				case let .collection(list): Label(list.title, systemImage: list.symbol)
			}
		}

		private func open() {
			switch item {
				case let .tab(tab): browser.choose(tab)
				case let .devices(category): browser.showDevices(category)
				case let .chips(kind): browser.showChips(kind)
				case let .collection(list): browser.showCollection(list)
			}
		}
	}

	/// The editor for one bar slot, straight on the sheet. The slot's tab is shown inverted. Picking another fills the
	/// slot and the editor stays open. The recent tab can't be edited.
	private struct TabEditor: View {
		@Environment(\.catalogue) private var catalogue
		@Environment(Browser.self) private var browser
		let slot: Int
		let bottomSpace: CGFloat

		private var tab: AppTab? { browser.barTabs.indices.contains(slot) ? browser.barTabs[slot] : nil }

		var body: some View {
			if let tab, slot < browser.pinnedTabs.count {
				List {
					ForEach(AppTab.sections(in: catalogue)) { section in
						let choices = section.tabs.filter { $0 == tab || !browser.pinnedTabs.contains($0) }
						if !choices.isEmpty {
							Section {
								ForEach(choices) { choice in
									row(for: choice, current: tab)
								}
							} header: {
								if !section.title.isEmpty {
									Text(section.title)
										.monospaced()
								}
							}
						}
					}
				}
				.scrollContentBackground(.hidden)
				.scrollEdgeEffectStyle(.soft, for: .all)
				// Each slot's list is its own view, so switching slots cross-fades the whole list instead of
				// blending its rows into the last one's.
				.id(slot)
			} else if tab != nil {
				Text("This tab shows your most recent tab. You can't edit this.")
					.foregroundStyle(.secondary)
					.multilineTextAlignment(.center)
					.padding(.horizontal, 20)
					.padding(.bottom, bottomSpace)
					.frame(maxWidth: .infinity, maxHeight: .infinity)
			}
		}

		/// The slot's current tab is shown inverted. Picking another puts it in the slot and keeps the editor open.
		private func row(for choice: AppTab, current: AppTab) -> some View {
			let isSelected = choice == current
			return Button {
				browser.replacePin(at: slot, with: choice)
				browser.editingTab = choice
			} label: {
				// One label view whose colour changes, so the outgoing row animates too.
				label(for: choice)
					.foregroundStyle(isSelected ? Color(uiColor: .systemBackground) : Color.primary)
					.frame(maxWidth: .infinity, alignment: .leading)
					.contentShape(.rect)
					.animation(.easeInOut(duration: 0.1), value: isSelected)
			}
			.buttonStyle(StillButtonStyle())
			.accessibilityAddTraits(isSelected ? .isSelected : [])
			.listRowBackground(
				// Material always sits underneath; the solid fill fades in and out over it.
				ZStack {
					Rectangle().fill(.ultraThinMaterial)
					Rectangle().fill(Color.primary).opacity(isSelected ? 1 : 0)
				}
				.animation(.easeInOut(duration: 0.1), value: isSelected)
			)
		}

		private func label(for choice: AppTab) -> some View {
			Label {
				Text(choice.title)
			} icon: {
				choice.icon(in: catalogue)
			}
		}
	}

#endif
