import SwiftData
import SwiftUI
#if os(iOS)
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
			case .devices: "Devices"
			case .software: "Software"
			case .chips: "Chips"
			case let .accessory(kind): kind.title
			case .collection: "Collection"
			case .events: "Apple Events"
			case .betas: "Beta Timelines"
			case .settings: "Settings"
			case .about: "About"
			case .glossary: "Glossary"
			case .wallpapers: "Wallpapers"
			case .utilities: "Utilities"
		}
	}

	/// Our own symbol, from the asset catalogue rather than the system's.
	static let eventsSymbol = "apple.logo.tvscreen"

	static let betasSymbol = "testtube.2"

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
			case .wallpapers: "photo.on.rectangle.angled"
			case .utilities: "wrench.and.screwdriver"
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
		/// The picture for a bar item, with a little space below it before the label.
		@MainActor func barImage(in catalogue: Catalogue) -> UIImage? {
			if case let .accessory(kind) = self, kind == .band {
				guard let picture = UIImage(named: Part.Kind.bandPicture) else { return nil }
				// The band picture is much taller than a tab bar icon, so it's drawn at icon height.
				let height: CGFloat = 25
				let size = CGSize(width: picture.size.width * height / picture.size.height, height: height)
				let scaled = UIGraphicsImageRenderer(size: size).image { _ in
					picture.draw(in: CGRect(origin: .zero, size: size))
				}
				return spaced(scaled)
			}
			let name = symbol(in: catalogue)
			guard let symbol = self == .events ? UIImage(named: name) : UIImage(systemName: name) else { return nil }
			return spaced(symbol)
		}

		/// Adds empty space under an icon, so the label doesn't sit against it.
		private func spaced(_ image: UIImage, below: CGFloat = 4) -> UIImage {
			let size = CGSize(width: image.size.width, height: image.size.height + below)
			return UIGraphicsImageRenderer(size: size).image { _ in
				image.draw(at: .zero)
			}.withRenderingMode(.alwaysTemplate)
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
			TabSection(title: "Catalogue", tabs: [.software]),
			TabSection(title: "Chips", tabs: [.chips]),
			TabSection(title: "Accessories", tabs: Part.Kind.visibleAccessoryKinds(in: catalogue).map(AppTab.accessory)),
			TabSection(title: "Collection", tabs: [.collection]),
			TabSection(title: "More", tabs: [.events, .betas, .glossary, .wallpapers, .utilities]),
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
			case .wallpapers: WallpapersView()
			case .utilities: UtilitiesView()
		}
	}
}

#if os(iOS)
	/// The compact tab bar. It's UIKit's, lifted into its own window so the All sheet can slide up under it.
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

	@MainActor final class TabBarCoordinator: NSObject, UITabBarControllerDelegate, UIAdaptivePresentationControllerDelegate {
		static let allIdentifier = "all"

		let browser: Browser
		var catalogue: Catalogue
		let modelContext: ModelContext
		let library: SavedLibrary
		/// Set while the selection is being changed from code, so it isn't taken for a tap.
		var isSyncing = false
		private var tabsByIdentifier: [String: UITab] = [:]
		private weak var tabController: TabController?
		/// The window the tab bar lives in. It sits above the main window, so the All sheet slides up under the bar.
		/// The bar leaves the screen for every other sheet.
		private var barWindow: PassthroughWindow?
		/// Holds the bar, and slides it off the bottom of the screen and back.
		private let barHolder = PassthroughView()
		private weak var barScene: UIScene?
		/// The All sheet, from when it's asked for until it starts to leave.
		private var panel: UIViewController?
		private weak var leavingPanel: UIViewController?
		/// What All shows behind its sheet: a picture of the page you were on. So All can be the selected tab while
		/// your page still appears to be there.
		private let allPage = AllPageController()
		private weak var pageBeneath: UIViewController?
		private var hasRestoredPanel = false
		/// Stand-ins for the bar's tabs during Customise. They look the same, but their pages are all the same picture,
		/// so selecting one is instant and nothing changes behind the sheet.
		private var standIns: [AppTab: UITab] = [:]
		private var showsStandIns = false
		/// How far the All tab's chevron has turned: 0 points up, 1 points down.
		private var chevronTurn: CGFloat = 0
		private var chevronGoal: CGFloat = 0
		/// How far the All tab has faded to grey for Customise: 0 on, 1 off.
		private var chevronOff: CGFloat = 0
		private var chevronOffGoal: CGFloat = 0
		private var chevronLink: CADisplayLink?
		var isPanelOpen: Bool { panel != nil }

		private lazy var allTab = UITab(title: "All", image: chevronImage(), identifier: TabBarCoordinator.allIdentifier) { [unowned self] _ in
			allPage
		}

		init(browser: Browser, catalogue: Catalogue, modelContext: ModelContext, library: SavedLibrary) {
			self.browser = browser
			self.catalogue = catalogue
			self.modelContext = modelContext
			self.library = library
		}

		/// Reuses the tabs already in the bar, so their pages and scroll positions survive a change.
		func tabs(for bar: [AppTab]) -> [UITab] {
			var current: [String: UITab] = [:]
			let tabs = bar.map { appTab -> UITab in
				let tab = tabsByIdentifier[appTab.identifier] ?? makeTab(appTab)
				current[appTab.identifier] = tab
				return tab
			}
			tabsByIdentifier = current
			return tabs + [allTab]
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

		/// All opens and closes its sheet. Any other tab closes the sheet and opens as usual.
		func tabBarController(_ controller: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
			if isSyncing { return true }
			let isAll = tab.identifier == TabBarCoordinator.allIdentifier
			// In Customise, a tap picks the tab to edit. All is off until it's done.
			if isPanelOpen, browser.customisesAll {
				guard let picked = standIns.first(where: { $0.value === tab })?.key else { return false }
				browser.editingSlot = browser.barTabs.firstIndex(of: picked)
				browser.editingTab = picked
				return true
			}
			if isPanelOpen {
				if isAll {
					// Selecting the page's tab from inside this call would be undone as the tap is turned down.
					Task { closePanel() }
					return false
				}
				dismissPanel()
				return true
			}
			// Another screen's own sheet is modal, so the bar waits until it's going.
			if let presented = controller.presentedViewController, presented !== leavingPanel {
				// One on its way out, or no longer on screen, can't hold up a tab. All has a sheet of its own to show, so it waits.
				let isLeaving = presented.isBeingDismissed || presented.viewIfLoaded?.window == nil
				guard isLeaving, !isAll else { return false }
			}
			if isAll {
				openPanel(animated: true)
				return isPanelOpen
			}
			return true
		}

		func attach(to controller: TabController) {
			tabController = controller
			controller.onLayout = { [weak self] in
				self?.liftTabBar()
				self?.restorePanel()
			}
			watchBar()
		}

		/// Keeps the bar in step with Customise, which SwiftUI doesn't pass to the host.
		private func watchBar() {
			withObservationTracking {
				_ = browser.customisesAll
				_ = browser.editingTab
				_ = browser.barTabs
			} onChange: { [weak self] in
				Task { @MainActor [weak self] in
					self?.updateBar()
					self?.watchBar()
				}
			}
		}

		/// Brings the bar in line with the pins, the recent tab, the open tab and Customise.
		func updateBar() {
			guard let controller = tabController else { return }
			let wasSyncing = isSyncing
			isSyncing = true
			defer { isSyncing = wasSyncing }

			let bar = browser.barTabs
			let isEditing = isPanelOpen && browser.customisesAll
			let wasEditing = showsStandIns
			let wanted = isEditing ? bar.map { standIn(for: $0) } + [allTab] : nil
			let names = wanted?.map(\.identifier) ?? bar.map(\.identifier) + [TabBarCoordinator.allIdentifier]
			if controller.tabs.map(\.identifier) != names {
				// All is in both sets of tabs, so it holds the selection while they swap.
				if isEditing || wasEditing { selectAll(in: controller) }
				// A changed tab fades in. The first build and the swap to and from stand-ins stay still.
				let animated = !controller.tabs.isEmpty && isEditing == wasEditing
				// The same timing as Customise: a short, critically damped ease with no bounce.
				UIView.animate(withDuration: 0.4, delay: 0, options: .curveEaseInOut) {
					controller.setTabs(wanted ?? tabs(for: bar), animated: animated)
				}
				showsStandIns = isEditing
			}
			controller.prominentTabIdentifier = TabBarCoordinator.allIdentifier

			// While the All sheet is up, All is selected, or the tab being edited.
			var open: UITab? = allTab
			if isEditing {
				if let editing = browser.editingTab, bar.contains(editing) { open = standIn(for: editing) }
			} else if !isPanelOpen {
				open = controller.tab(forIdentifier: browser.tab.identifier)
			}
			if open === allTab {
				selectAll(in: controller)
			} else if let open, controller.selectedTab !== open {
				controller.selectedTab = open
			}
			if allTab.isEnabled == isEditing {
				allTab.isEnabled = !isEditing
				fadeChevron(off: isEditing)
			}
		}

		/// All is off during Customise, and a tab that's off might refuse the selection, so it's turned on first.
		/// `updateBar` turns it off again.
		private func selectAll(in controller: UITabBarController) {
			guard controller.selectedTab !== allTab else { return }
			allTab.isEnabled = true
			controller.selectedTab = allTab
		}

		private func standIn(for appTab: AppTab) -> UITab {
			if let existing = standIns[appTab] { return existing }
			let page = AllPageController()
			// Whatever is selected now already shows the picture.
			if let shown = tabController?.selectedViewController?.view {
				page.view.frame = shown.bounds
				page.show(shown.snapshotView(afterScreenUpdates: false))
			}
			let tab = UITab(title: appTab.title, image: appTab.barImage(in: catalogue), identifier: "edit.\(appTab.identifier)") { _ in page }
			standIns[appTab] = tab
			return tab
		}

		func tearDown() {
			tabController?.onLayout = nil
			dismissPanel()
			chevronLink?.invalidate()
			chevronLink = nil
			if let barScene { TabBarCovers.shared.watch(barScene, changed: nil) }
			barWindow?.isHidden = true
			barWindow = nil
		}

		/// Moves the tab bar into its own window above the main one, and keeps it at the bottom as the layout changes.
		private func liftTabBar() {
			guard let controller = tabController, let window = controller.view.window, let scene = window.windowScene else { return }
			if barWindow == nil {
				let overlay = PassthroughWindow(windowScene: scene)
				overlay.windowLevel = .normal + 1
				overlay.backgroundColor = .clear
				let root = UIViewController()
				root.view.backgroundColor = .clear
				overlay.rootViewController = root
				root.view.addSubview(barHolder)
				barWindow = overlay
				barScene = scene
				TabBarCovers.shared.watch(scene) { [weak self] in self?.slideBar(down: $0) }
				// A sheet can be up before the bar is, as on the first launch.
				let isCovered = TabBarCovers.shared.isCovered(scene)
				overlay.isHidden = isCovered
				isBarDown = isCovered
			}
			guard let overlay = barWindow, let root = overlay.rootViewController?.view else { return }
			overlay.frame = window.bounds
			// Not its frame, which means nothing while it's slid down.
			barHolder.bounds = CGRect(origin: .zero, size: root.bounds.size)
			barHolder.center = CGPoint(x: root.bounds.midX, y: root.bounds.midY)
			let bar = controller.tabBar
			if bar.superview !== barHolder {
				let frame = bar.convert(bar.bounds, to: window)
				bar.removeFromSuperview()
				barHolder.addSubview(bar)
				bar.frame = frame
			}
			bar.frame = CGRect(x: 0, y: root.bounds.height - bar.frame.height, width: root.bounds.width, height: bar.frame.height)
			// Only once it's all the way down, or a layout during the slide would cut it short.
			if isBarDown, overlay.isHidden { barHolder.transform = downTransform }
		}

		private var isBarDown = false

		/// Far enough that the part of the glass above the bar goes too.
		private var downTransform: CGAffineTransform {
			CGAffineTransform(translationX: 0, y: (tabController?.tabBar.frame.height ?? 100) + 40)
		}

		/// Takes the bar off the bottom of the screen while a sheet is up, and brings it back as the sheet leaves.
		private func slideBar(down: Bool) {
			guard let barWindow, isBarDown != down else { return }
			isBarDown = down
			barWindow.isHidden = false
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
			} completion: { [weak self] _ in
				// Once it's down its window goes too, as the window on top decides whether the status bar shows.
				guard let self, isBarDown else { return }
				barWindow?.isHidden = true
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
			if let page = controller.selectedViewController, page !== allPage {
				pageBeneath = page
				allPage.view.frame = controller.view.bounds
				allPage.show(page.view.snapshotView(afterScreenUpdates: !animated))
			}

			let barHeight = controller.tabBar.frame.height - (controller.view.window?.safeAreaInsets.bottom ?? 0)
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
			reselectPage()
		}

		/// Closes the sheet and selects the tab for the page that's showing, or the one just picked from All.
		func closePanel() {
			guard isPanelOpen else { return }
			dismissPanel()
			reselectPage()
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
			// The real tabs have to be back before one can be selected.
			if showsStandIns { updateBar() }
			standIns = [:]
			turnChevron(down: false)
		}

		/// Flips the All tab's chevron. UIKit swaps a tab's image without animating, so each frame is its own image.
		private func turnChevron(down: Bool) {
			chevronGoal = down ? 1 : 0
			if UIAccessibility.isReduceMotionEnabled {
				chevronTurn = chevronGoal
				allTab.image = chevronImage()
			} else {
				startChevronLink()
			}
		}

		/// Fades the All tab's chevron to grey, or back, on the same timing as the turn.
		private func fadeChevron(off: Bool) {
			chevronOffGoal = off ? 1 : 0
			if UIAccessibility.isReduceMotionEnabled {
				chevronOff = chevronOffGoal
				allTab.image = chevronImage()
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
			allTab.image = chevronImage()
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

		private func reselectPage() {
			// A tab that isn't in the bar yet is selected when the bar catches up.
			guard let tab = tabController?.tab(forIdentifier: browser.tab.identifier) else { return }
			select(tab)
		}

		private func select(_ tab: UITab) {
			guard let controller = tabController, controller.selectedTab !== tab else { return }
			isSyncing = true
			controller.selectedTab = tab
			isSyncing = false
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
			reselectPage()
		}

		/// A tap on the bar opens that tab. It doesn't count as a pick from All.
		func tabBarController(_: UITabBarController, didSelectTab selectedTab: UITab, previousTab _: UITab?) {
			guard !isSyncing, let chosen = AppTab(identifier: selectedTab.identifier), browser.tab != chosen else { return }
			browser.tab = chosen
		}

		/// Switching tabs blurs from the old page to the new one.
		func tabBarController(_: UITabBarController, animationControllerForTransitionFrom fromController: UIViewController, to toController: UIViewController) -> UIViewControllerAnimatedTransitioning? {
			// All shows a picture of the page you're on, so going to it and back again isn't a change.
			if toController is AllPageController || (fromController === allPage && toController === pageBeneath) { return nil }
			return TabFadeTransition()
		}
	}

	/// A window that passes touches through everywhere except the tab bar, so the pages underneath stay usable.
	final class PassthroughWindow: UIWindow {
		override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
			guard let hitView = super.hitTest(point, with: event) else { return nil }
			// The class-name check should be re-checked after major iOS updates.
			if hitView == rootViewController?.view || String(describing: type(of: hitView)).contains("UITransitionView") {
				return nil
			}
			return hitView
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

	/// The All tab's page: a still picture of the page behind the sheet.
	final class AllPageController: UIViewController {
		private var picture: UIView?

		override func viewDidLoad() {
			super.viewDidLoad()
			view.backgroundColor = .systemBackground
		}

		func show(_ snapshot: UIView?) {
			picture?.removeFromSuperview()
			picture = snapshot
			guard let snapshot else { return }
			snapshot.frame = view.bounds
			snapshot.autoresizingMask = [.flexibleWidth, .flexibleHeight]
			view.addSubview(snapshot)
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

	/// A round glass button with one symbol. Filled, it's solid with the symbol knocked out.
	private struct PanelButton: View {
		static let size: CGFloat = 44

		let title: String
		let symbol: String
		let isFilled: Bool
		let action: () -> Void

		var body: some View {
			Button(action: action) {
				Image(systemName: symbol)
					.font(.system(size: 19, weight: .medium))
					.foregroundStyle(isFilled ? Color(uiColor: .systemBackground) : Color.primary)
					.frame(width: Self.size, height: Self.size)
					.contentShape(.circle)
			}
			.buttonStyle(StillButtonStyle())
			.glassEffect(isFilled ? .regular.tint(Color.primary).interactive() : .regular.interactive(), in: .circle)
			.accessibilityLabel(title)
		}
	}

	/// Keeps the label still while a finger is down.
	private struct StillButtonStyle: ButtonStyle {
		func makeBody(configuration: Configuration) -> some View {
			configuration.label
		}
	}

	/// Every screen in one list, in the glass sheet under the tab bar. Tap a screen to open it. Customise swaps the
	/// list for a hint: tap a tab in the bar to edit it.
	private struct AllPanel: View {
		@Environment(\.catalogue) private var catalogue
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
					listContent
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
			.windowStyle()
		}

		private var listContent: some View {
			List {
				ForEach(AppTab.sections(in: catalogue)) { section in
					Section {
						ForEach(section.tabs) { tab in
							rows(for: tab)
								.listRowBackground(Rectangle().fill(.ultraThinMaterial))
						}
					} header: {
						if !section.title.isEmpty { sectionHeader(section) }
					}
				}
			}
			.scrollContentBackground(.hidden)
			.contentMargins(.bottom, bottomSpace + 20, for: .scrollContent)
		}

		/// A tab's row, or for a tab that's a list of lists, a row for each list.
		@ViewBuilder private func rows(for tab: AppTab) -> some View {
			switch tab {
				case .collection:
					ForEach(CollectionSection.allCases) { list in
						row(for: list)
					}
				case .devices:
					ForEach(DeviceCategory.allCases) { category in
						row(for: category)
					}
				case .chips:
					ForEach(Part.Kind.chipKinds.filter { !catalogue.parts($0).isEmpty }) { kind in
						row(for: kind)
					}
				default:
					row(for: tab)
			}
		}

		private func row(for tab: AppTab) -> some View {
			openButton(isPinned: browser.pinnedTabs.contains(tab)) {
				browser.choose(tab)
			} label: {
				Label {
					Text(tab.title)
				} icon: {
					tab.icon(in: catalogue)
				}
			}
		}

		/// A list of lists shows the pin in its header, since its rows are what's listed underneath.
		@ViewBuilder private func sectionHeader(_ section: TabSection) -> some View {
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

		private func row(for list: CollectionSection) -> some View {
			openButton(isPinned: false) {
				browser.showCollection(list)
			} label: {
				Label(list.title, systemImage: list.symbol)
			}
		}

		private func row(for category: DeviceCategory) -> some View {
			openButton(isPinned: false) {
				browser.showDevices(category)
			} label: {
				Label(category.title, systemImage: category.symbol)
			}
		}

		private func row(for kind: Part.Kind) -> some View {
			openButton(isPinned: false) {
				browser.showChips(kind)
			} label: {
				Label(kind.title, systemImage: kind.symbol)
			}
		}

		private func openButton(isPinned: Bool, open: @escaping () -> Void, @ViewBuilder label: () -> some View) -> some View {
			Button {
				open()
				close()
			} label: {
				HStack {
					label()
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
