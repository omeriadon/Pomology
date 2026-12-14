import SwiftData
import SwiftUI
#if os(iOS)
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
			TabSection(title: "Library", tabs: [.collection]),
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
	/// The compact tab bar. It's UIKit's, so All can be a panel that sits under the bar, and the bar can refuse
	/// tab changes while the panel is open.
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
			let controller = UITabBarController()
			controller.delegate = context.coordinator
			sync(controller, coordinator: context.coordinator)
			return controller
		}

		func updateUIViewController(_ controller: UITabBarController, context: Context) {
			sync(controller, coordinator: context.coordinator)
		}

		/// Brings the bar in line with the pins, the recent tab and the open tab.
		private func sync(_ controller: UITabBarController, coordinator: TabBarCoordinator) {
			let wanted = tabs.map(\.identifier) + [TabBarCoordinator.allIdentifier]
			coordinator.isSyncing = true
			defer { coordinator.isSyncing = false }
			if controller.tabs.map(\.identifier) != wanted {
				controller.setTabs(coordinator.tabs(for: tabs), animated: false)
			}
			controller.prominentTabIdentifier = TabBarCoordinator.allIdentifier
			if controller.selectedTab?.identifier != tab.identifier, let selected = controller.tab(forIdentifier: tab.identifier) {
				controller.selectedTab = selected
			}
		}
	}

	@MainActor final class TabBarCoordinator: NSObject, UITabBarControllerDelegate {
		static let allIdentifier = "all"

		let browser: Browser
		let catalogue: Catalogue
		let modelContext: ModelContext
		/// Set while the bar is being brought up to date, so the lock on tab changes doesn't apply to it.
		var isSyncing = false
		private var tabsByIdentifier: [String: UITab] = [:]
		private lazy var allTab = UITab(title: "All", image: UIImage(systemName: "square.grid.3x3"), identifier: TabBarCoordinator.allIdentifier) { _ in
			UIViewController()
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

		/// The All button opens a sheet over the tabs. While it's up, the bar can't change tabs.
		func tabBarController(_ tabBarController: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
			if isSyncing { return true }
			if tab.identifier == TabBarCoordinator.allIdentifier {
				if tabBarController.presentedViewController != nil {
					tabBarController.dismiss(animated: true)
				} else {
					presentAll(from: tabBarController)
				}
				return false
			}
			return tabBarController.presentedViewController == nil
		}

		private func presentAll(from tabBarController: UITabBarController) {
			let panel = AllPanel()
				.environment(browser)
				.environment(\.catalogue, catalogue)
			let host = UIHostingController(rootView: panel)
			if let sheet = host.sheetPresentationController {
				sheet.detents = [.medium(), .large()]
				sheet.prefersGrabberVisible = true
			}
			tabBarController.present(host, animated: true)
		}

		/// A tap on the bar opens that tab. It doesn't count as a pick from All.
		func tabBarController(_: UITabBarController, didSelectTab selectedTab: UITab, previousTab _: UITab?) {
			guard let chosen = AppTab(identifier: selectedTab.identifier), browser.tab != chosen else { return }
			browser.tab = chosen
		}

		/// Switching tabs fades and blurs the old page out and the new one in.
		func tabBarController(_: UITabBarController, animationControllerForTransitionFrom _: UIViewController, to _: UIViewController) -> UIViewControllerAnimatedTransitioning? {
			TabFadeTransition()
		}
	}

	/// Fades and blurs the outgoing tab away, and brings the incoming one in from the same blur.
	final class TabFadeTransition: NSObject, UIViewControllerAnimatedTransitioning {
		private let duration: TimeInterval = 0.3

		func transitionDuration(using _: UIViewControllerContextTransitioning?) -> TimeInterval {
			duration
		}

		func animateTransition(using transitionContext: UIViewControllerContextTransitioning) {
			guard
				let fromVC = transitionContext.viewController(forKey: .from),
				let toVC = transitionContext.viewController(forKey: .to),
				let fromView = fromVC.view,
				let toView = toVC.view
			else {
				transitionContext.completeTransition(!transitionContext.transitionWasCancelled)
				return
			}
			toView.frame = transitionContext.finalFrame(for: toVC)
			transitionContext.containerView.addSubview(toView)

			let blurOut = blurOverlay(on: fromView, effect: nil)
			let blurIn = blurOverlay(on: toView, effect: UIBlurEffect(style: .systemThinMaterial))
			toView.alpha = 0

			let animator = UIViewPropertyAnimator(duration: duration, curve: .easeOut) {
				fromView.alpha = 0
				blurOut.effect = UIBlurEffect(style: .systemThinMaterial)
				toView.alpha = 1
				blurIn.effect = nil
			}
			animator.addCompletion { _ in
				blurOut.removeFromSuperview()
				blurIn.removeFromSuperview()
				fromView.alpha = 1
				toView.alpha = 1
				transitionContext.completeTransition(!transitionContext.transitionWasCancelled)
			}
			animator.startAnimation()
		}

		private func blurOverlay(on view: UIView, effect: UIVisualEffect?) -> UIVisualEffectView {
			let overlay = UIVisualEffectView(effect: effect)
			overlay.frame = view.bounds
			overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
			view.addSubview(overlay)
			return overlay
		}
	}

	/// Every screen in one list, shown in a native sheet. Tap a screen to open it. Customise pins up to three of them to the bar.
	private struct AllPanel: View {
		@Environment(\.catalogue) private var catalogue
		@Environment(\.dismiss) private var dismiss
		@Environment(Browser.self) private var browser
		@State private var isCustomising = false

		var body: some View {
			NavigationStack {
				List {
					ForEach(AppTab.sections(in: catalogue)) { section in
						Section(section.title) {
							ForEach(section.tabs) { tab in
								row(for: tab)
									.listRowBackground(Rectangle().fill(.ultraThinMaterial))
							}
						}
					}
				}
				// Turning customise on or off swaps the rows, which shouldn't animate.
				.animation(nil, value: isCustomising)
				.toolbarTitleView("All")
				.toolbar {
					ToolbarItem(placement: .topBarLeading) {
						ZStack {
							if isCustomising {
								Button("Done") {
									isCustomising = false
								}
								.transition(.blurOpacity)
							} else {
								Button("Customise") {
									isCustomising = true
								}
								.transition(.blurOpacity)
							}
						}
						.animation(.easeOut(duration: 0.2), value: isCustomising)
					}
					ToolbarItem(placement: .topBarTrailing) {
						Button("Close", systemImage: "xmark", role: .close) {
							dismiss()
						}
					}
				}
			}
		}

		/// While customising, each row is a switch that pins the tab. Otherwise it opens the tab.
		@ViewBuilder private func row(for tab: AppTab) -> some View {
			let isPinned = browser.pinnedTabs.contains(tab)
			let isFull = browser.pinnedTabs.count >= Browser.maximumPinned
			if isCustomising {
				Toggle(isOn: Binding(get: { isPinned }, set: { _ in browser.togglePin(tab) })) {
					Label {
						Text(tab.title)
					} icon: {
						tab.icon(in: catalogue)
					}
				}
				.disabled(!isPinned && isFull)
			} else {
				Button {
					browser.choose(tab)
					dismiss()
				} label: {
					HStack {
						Label {
							Text(tab.title)
						} icon: {
							tab.icon(in: catalogue)
						}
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
	}
#endif
