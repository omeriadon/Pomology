import Observation
import SwiftData
import SwiftUI
#if os(iOS)
	import QuartzCore
	import UIKit
#endif

extension AppTab {
	/// The name under the tab, and in All.
	var title: String {
		switch self {
			case .devices: "Devices"
			case .software: "Software"
			case .chips: "Chips"
			case let .accessory(kind): kind.title
			case .collection: "Collection"
			case .settings: "Settings"
			case .about: "About"
		}
	}

	@MainActor func symbol(in catalogue: Catalogue) -> String {
		switch self {
			case .devices: CurrentDevice.symbol(in: catalogue)
			case .software: "square.stack.3d.up"
			case .chips: "cpu"
			case let .accessory(kind): kind.symbol
			case .collection: "books.vertical"
			case .settings: "gearshape"
			case .about: "info.circle"
		}
	}

	@MainActor @ViewBuilder func icon(in catalogue: Catalogue) -> some View {
		if case let .accessory(kind) = self {
			kind.icon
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
			guard let symbol = UIImage(systemName: symbol(in: catalogue)) else { return nil }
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
			TabSection(title: "Catalogue", tabs: [.software, .chips]),
			TabSection(title: "Accessories", tabs: Part.Kind.visibleAccessoryKinds(in: catalogue).map(AppTab.accessory)),
			TabSection(title: "Collection", tabs: [.collection]),
			TabSection(title: "Settings", tabs: [.settings, .about]),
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
			case .settings: SettingsView()
			case .about: AboutView()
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

		func makeCoordinator() -> TabBarCoordinator {
			TabBarCoordinator(browser: browser, catalogue: catalogue, modelContext: modelContext)
		}

		func makeUIViewController(context: Context) -> UITabBarController {
			let controller = TabController()
			controller.delegate = context.coordinator
			sync(controller, coordinator: context.coordinator)
			context.coordinator.attach(to: controller)
			return controller
		}

		func updateUIViewController(_ controller: UITabBarController, context: Context) {
			sync(controller, coordinator: context.coordinator)
		}

		static func dismantleUIViewController(_: UITabBarController, coordinator: TabBarCoordinator) {
			coordinator.tearDown()
		}

		/// Brings the bar in line with the pins, the recent tab and the open tab.
		private func sync(_ controller: UITabBarController, coordinator: TabBarCoordinator) {
			let wanted = tabs.map(\.identifier) + [TabBarCoordinator.allIdentifier]
			coordinator.isSyncing = true
			defer { coordinator.isSyncing = false }
			if controller.tabs.map(\.identifier) != wanted {
				// Animated once the bar exists, so a new recent tab fades in. The first build stays still.
				controller.setTabs(coordinator.tabs(for: tabs), animated: !controller.tabs.isEmpty)
			}
			controller.prominentTabIdentifier = TabBarCoordinator.allIdentifier
			// While the All sheet is up, All stays the selected tab.
			let open = coordinator.isPanelOpen ? TabBarCoordinator.allIdentifier : tab.identifier
			if controller.selectedTab?.identifier != open, let selected = controller.tab(forIdentifier: open) {
				controller.selectedTab = selected
			}
		}
	}

	@MainActor final class TabBarCoordinator: NSObject, UITabBarControllerDelegate, UIAdaptivePresentationControllerDelegate {
		static let allIdentifier = "all"

		let browser: Browser
		let catalogue: Catalogue
		let modelContext: ModelContext
		/// Set while the selection is being changed from code, so it isn't taken for a tap.
		var isSyncing = false
		private var tabsByIdentifier: [String: UITab] = [:]
		private weak var tabController: TabController?
		/// The window the tab bar lives in. It sits above the main window, so the All sheet slides up under the bar.
		private var barWindow: PassthroughWindow?
		/// The All sheet, from when it's asked for until it starts to leave.
		private var panel: UIViewController?
		private weak var leavingPanel: UIViewController?
		/// What All shows behind its sheet: a picture of the page you were on. So All can be the selected tab while
		/// your page still appears to be there.
		private let allPage = AllPageController()
		private weak var pageBeneath: UIViewController?
		private var hasRestoredPanel = false
		/// The transparent buttons laid over the bar's tabs while Customise is open. Each one opens its tab's menu.
		private var editButtons: [UIButton] = []
		var isPanelOpen: Bool { panel != nil }

		private lazy var allTab = UITab(title: "All", image: UIImage(systemName: "chevron.up"), identifier: TabBarCoordinator.allIdentifier) { [unowned self] _ in
			allPage
		}

		init(browser: Browser, catalogue: Catalogue, modelContext: ModelContext) {
			self.browser = browser
			self.catalogue = catalogue
			self.modelContext = modelContext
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
			return UIHostingController(rootView: screen)
		}

		/// All opens and closes its sheet. Any other tab closes the sheet and opens as usual.
		func tabBarController(_ controller: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
			if isSyncing { return true }
			let isAll = tab.identifier == TabBarCoordinator.allIdentifier
			// Customise is for editing the bar, so only All gets through. The tabs are edited from their own buttons.
			// Pins are saved as they change, so tapping All finishes Customise and closes the sheet.
			if browser.customisesAll {
				guard isAll else { return false }
				browser.customisesAll = false
				Task { closePanel() }
				return false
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
			// Another screen's own sheet is modal, so the bar waits until it's gone.
			guard controller.presentedViewController == nil || controller.presentedViewController === leavingPanel else { return false }
			if isAll { openPanel(animated: true) }
			return true
		}

		func attach(to controller: TabController) {
			tabController = controller
			controller.onLayout = { [weak self] in
				self?.liftTabBar()
				self?.restorePanel()
			}
			watchCustomising()
		}

		/// Follows the Customise setting, so the tab buttons appear and go with it.
		private func watchCustomising() {
			withObservationTracking {
				_ = browser.customisesAll
			} onChange: { [weak self] in
				Task { @MainActor in
					self?.refreshEditing()
					self?.watchCustomising()
				}
			}
		}

		/// Lays a transparent button over each editable tab in the bar. Tapping one opens its menu from that spot.
		private func refreshEditing() {
			editButtons.forEach { $0.removeFromSuperview() }
			editButtons = []
			guard browser.customisesAll, let controller = tabController, let root = barWindow?.rootViewController?.view else { return }
			let bar = controller.tabBar
			bar.layoutIfNeeded()
			let frames = tabFrames(in: bar, count: controller.tabs.count)
			// The All tab is last and has no button, so its taps still open and close the sheet.
			for (index, tab) in browser.barTabs.enumerated() where frames.indices.contains(index) {
				let button = UIButton(type: .custom)
				button.frame = bar.convert(frames[index], to: root)
				button.showsMenuAsPrimaryAction = true
				button.menu = editMenu(for: tab, slot: index < browser.pinnedTabs.count ? index : nil)
				button.accessibilityLabel = "Edit \(tab.title)"
				root.addSubview(button)
				editButtons.append(button)
			}
		}

		/// Where each tab sits in the bar, in the bar's own coordinates. Reads the items UIKit draws, and falls back
		/// to equal widths if they can't be found.
		private func tabFrames(in bar: UITabBar, count: Int) -> [CGRect] {
			var items: [UIControl] = []
			func collect(_ view: UIView) {
				for subview in view.subviews {
					if let control = subview as? UIControl {
						items.append(control)
					} else {
						collect(subview)
					}
				}
			}
			collect(bar)
			let frames = items
				.map { $0.convert($0.bounds, to: bar) }
				.filter { $0.width > 0 }
				.sorted { $0.midX < $1.midX }
			if frames.count == count { return frames }
			let slot = bar.bounds.width / CGFloat(max(count, 1))
			return (0 ..< count).map { CGRect(x: CGFloat($0) * slot, y: 0, width: slot, height: bar.bounds.height) }
		}

		/// A pinned tab's menu lists what the slot can show, with Move and Remove. The recent tab can't be edited.
		private func editMenu(for tab: AppTab, slot: Int?) -> UIMenu {
			guard let slot else {
				let note = UIAction(title: "This tab shows your most recent tab. You can't edit this.", attributes: .disabled) { _ in }
				return UIMenu(children: [note])
			}
			let pinned = browser.pinnedTabs
			let moveLeft = UIAction(title: "Move Left", image: UIImage(systemName: "arrow.left"), attributes: slot == 0 ? .disabled : []) { [weak self] _ in
				self?.browser.movePin(from: slot, to: slot - 1)
				self?.applyBar()
			}
			let moveRight = UIAction(title: "Move Right", image: UIImage(systemName: "arrow.right"), attributes: slot >= pinned.count - 1 ? .disabled : []) { [weak self] _ in
				self?.browser.movePin(from: slot, to: slot + 1)
				self?.applyBar()
			}
			let remove = UIAction(title: "Remove", image: UIImage(systemName: "trash"), attributes: .destructive) { [weak self] _ in
				self?.browser.togglePin(tab)
				self?.applyBar()
			}
			let choices: [UIMenu] = AppTab.sections(in: catalogue).compactMap { section in
				let options = section.tabs.filter { !pinned.contains($0) }.map { choice in
					UIAction(title: choice.title, image: UIImage(systemName: choice.symbol(in: catalogue))) { [weak self] _ in
						self?.browser.replacePin(at: slot, with: choice)
						self?.applyBar()
					}
				}
				return options.isEmpty ? nil : UIMenu(title: section.title, options: .displayInline, children: options)
			}
			return UIMenu(children: [UIMenu(options: .displayInline, children: [moveLeft, moveRight])]
				+ choices
				+ [UIMenu(options: .displayInline, children: [remove])])
		}

		/// Puts the bar in step with the pins. It's not animated, so the bar matches at once, then the tab buttons follow.
		private func applyBar() {
			guard let controller = tabController else { return }
			isSyncing = true
			controller.setTabs(tabs(for: browser.barTabs), animated: false)
			isSyncing = false
			refreshEditing()
		}

		func tearDown() {
			tabController?.onLayout = nil
			dismissPanel()
			editButtons.forEach { $0.removeFromSuperview() }
			editButtons = []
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
				barWindow = overlay
				overlay.isHidden = false
			}
			guard let overlay = barWindow, let root = overlay.rootViewController?.view else { return }
			overlay.frame = window.bounds
			let bar = controller.tabBar
			if bar.superview !== root {
				let frame = bar.convert(bar.bounds, to: window)
				bar.removeFromSuperview()
				root.addSubview(bar)
				bar.frame = frame
			}
			bar.frame = CGRect(x: 0, y: root.bounds.height - bar.frame.height, width: root.bounds.width, height: bar.frame.height)
		}

		/// Puts the All sheet back up if it was up when the app was quit.
		private func restorePanel() {
			guard !hasRestoredPanel, tabController?.view.window != nil else { return }
			hasRestoredPanel = true
			guard browser.showsAll else { return }
			Task {
				openPanel(animated: false)
				select(allTab)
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
				// Keeps the sheet glass even though it's large.
				sheet.backgroundEffect = UIGlassEffect(style: .clear)
			}
			host.presentationController?.delegate = self
			panel = host
			browser.showsAll = true
			setAllIcon(open: true)

			// The last sheet may still be on its way down.
			if let leaving = controller.presentedViewController, leaving === leavingPanel, let coordinator = leaving.transitionCoordinator {
				coordinator.animate(alongsideTransition: nil) { [weak self] _ in
					guard self?.panel === host else { return }
					controller.present(host, animated: animated)
				}
			} else {
				controller.present(host, animated: animated)
			}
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
			setAllIcon(open: false)
		}

		/// Swaps the All tab's chevron, animating the symbol on the bar's own image view where it can be found.
		private func setAllIcon(open: Bool) {
			let image = UIImage(systemName: open ? "chevron.down" : "chevron.up")?.withRenderingMode(.alwaysTemplate)
			if let image, let view = allTabImageView() {
				view.setSymbolImage(image, contentTransition: .replace.downUp)
			}
			allTab.image = image
		}

		/// All is the last item in the bar, so its image is the rightmost one.
		private func allTabImageView() -> UIImageView? {
			guard let bar = tabController?.tabBar else { return nil }
			var found: [UIImageView] = []
			func collect(_ view: UIView) {
				for subview in view.subviews {
					if let image = subview as? UIImageView, image.image != nil { found.append(image) }
					collect(subview)
				}
			}
			collect(bar)
			return found.max { $0.convert($0.bounds, to: bar).midX < $1.convert($1.bounds, to: bar).midX }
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
			if toController === allPage || (fromController === allPage && toController === pageBeneath) { return nil }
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
			NavigationStack {
				Group {
					if isCustomising {
						Text("Tap a tab below to edit it.")
							.foregroundStyle(.secondary)
							.multilineTextAlignment(.center)
							.frame(maxWidth: .infinity, maxHeight: .infinity)
							.padding(.bottom, bottomSpace)
							.transition(.opacity)
					} else {
						listContent
							.transition(.opacity)
					}
				}
				.animation(.smooth(duration: 0.3), value: isCustomising)
				.navigationBarTitleDisplayMode(.inline)
				.windowStyle()
				.toolbar {
					// Two separate buttons, so the toolbar morphs one out and the other in.
					if isCustomising {
						ToolbarItem(placement: .topBarLeading) {
							Button("Done") {
								withAnimation { browser.customisesAll = false }
							}
						}
					} else {
						ToolbarItem(placement: .topBarLeading) {
							Button("Customise") {
								withAnimation { browser.customisesAll = true }
							}
						}
					}
					ToolbarItem(placement: .topBarTrailing) {
						Button("Close", systemImage: "xmark", role: .close) {
							close()
						}
					}
				}
			}
		}

		private var listContent: some View {
			List {
				ForEach(AppTab.sections(in: catalogue)) { section in
					Section {
						ForEach(section.tabs) { tab in
							Group {
								// Collection is one tab to pin, but each of its lists opens from here.
								if tab == .collection {
									ForEach(CollectionSection.allCases) { list in
										row(for: list)
									}
								} else {
									row(for: tab)
								}
							}
							.listRowBackground(Rectangle().fill(.ultraThinMaterial))
						}
					} header: {
						sectionHeader(section)
					}
				}
				Section {
					Color.clear
						.frame(height: bottomSpace)
						.listRowBackground(Color.clear)
						.listRowSeparator(.hidden)
						.accessibilityHidden(true)
				}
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

		/// Collection's header shows the pin, since its lists are what's listed underneath.
		@ViewBuilder private func sectionHeader(_ section: TabSection) -> some View {
			let showsPin = section.tabs == [.collection] && browser.pinnedTabs.contains(.collection)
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

#endif
