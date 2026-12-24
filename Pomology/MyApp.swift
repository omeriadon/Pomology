import CoreSpotlight
import SwiftData
import SwiftUI

@main struct MyApp: App {
	#if os(iOS)
		@UIApplicationDelegateAdaptor(AppNotificationDelegate.self) private var notificationDelegate
	#elseif os(macOS)
		@NSApplicationDelegateAdaptor(AppNotificationDelegate.self) private var notificationDelegate
	#endif
	@State private var browser: Browser
	@State private var library: SavedLibrary
	@Environment(\.scenePhase) private var scenePhase
	/// Syncs through iCloud. Every window has to share this one, or they'd sync separately.
	private let savedDevices = PomologyStore.container

	init() {
		// Siri, Spotlight and notifications open pages through this same navigation.
		let browser = Browser()
		_browser = State(initialValue: browser)
		AppBridge.browser = browser
		if #available(iOS 27.3, macOS 27.3, *) {
			Task.detached(priority: .utility) {
				await CatalogueIndexer.indexIfNeeded()
			}
		}
		_library = State(initialValue: SavedLibrary(context: savedDevices.mainContext))
		#if os(macOS)
			NSWindow.allowsAutomaticWindowTabbing = false
		#endif
		// Reads the catalogue and its photos off the main thread, so they're ready before a screen asks for them.
		Task.detached(priority: .userInitiated) {
			await ImageStore.shared.preload(Catalogue.bundled.imageURLs)
		}
		// The photo list is read here for the same reason. It's a big file, and the first photo needs it.
		Task.detached(priority: .userInitiated) {
			_ = CatalogueFiles.imageIndex()
		}
		// Asks what to download the first time, and after that checks for new data quietly: one small request, and nothing downloads unless something changed.
		CatalogueStore.shared.start()
		PushManager.shared.start()
	}

	var body: some Scene {
		WindowGroup {
			RootView()
				.catalogueDownloads()
				.windowStyle()
				.followsSavedDevices()
				.environment(browser)
				.environment(library)
				.onOpenURL { url in
					if let link = DeepLink(url) { browser.open(link, in: Catalogue.bundled) }
				}
				// Spotlight's "Search in App" button. `CoreSpotlightContinuation` in Info.plist is what shows it.
				.onContinueUserActivity(CSQueryContinuationActionType) { activity in
					guard let query = activity.userInfo?[CSSearchQueryString] as? String else { return }
					AppBridge.search(query)
				}
				.onChange(of: scenePhase) { _, phase in
					// Every time the app comes back, the data is brought up to date without a word.
					if phase == .active, !CatalogueStore.shared.needsChoice {
						CatalogueStore.shared.refreshIfStale(after: 60)
					}
				}
			#if os(macOS)
				.frame(minWidth: 941, minHeight: 589)
			#endif
		}
		.modelContainer(savedDevices)
		#if os(iOS)
			.backgroundTask(.appRefresh(CatalogueStore.refreshTaskID)) {
				await CatalogueStore.shared.refreshAndWait()
			}
		#endif
		#if os(macOS)
		.defaultSize(width: 1100, height: 720)
		.windowResizability(.contentMinSize)
		#endif
		.commands {
			#if os(macOS)
				CommandGroup(replacing: .appInfo) {
					AboutCommand()
				}
			#endif
			AppCommands(browser: browser, library: library)
		}

		WindowGroup("Pomology", id: "page", for: Route.self) { $route in
			NavigationStack {
				if let route {
					DestinationView(route: route)
						.navigationDestination(for: Route.self, destination: { DestinationView(route: $0) })
				}
			}
			.windowStyle()
			.followsSavedDevices()
			.environment(browser)
			.environment(library)
		}
		.modelContainer(savedDevices)
		// It needs a page to show, so there's no menu item to open an empty one.
		.commandsRemoved()
		#if os(macOS)
			.defaultSize(width: 620, height: 760)
		#endif

		#if os(macOS)
			// A section of the sidebar, opened with a double-click.
			WindowGroup("Pomology", id: "section", for: SidebarDestination.self) { $destination in
				if let destination {
					SectionWindow(destination: destination)
						.windowStyle()
						.followsSavedDevices()
						.environment(browser)
						.environment(library)
						.frame(minWidth: 640, minHeight: 480)
				}
			}
			.modelContainer(savedDevices)
			.commandsRemoved()
			.defaultSize(width: 980, height: 720)

			// Utilities don't appear in the main window on the Mac. There's one window for them.
			Window("Utilities", id: "utilities") {
				UtilitiesWindow()
					.windowStyle()
					.followsSavedDevices()
					.environment(browser)
					.environment(library)
					.frame(minWidth: 760, minHeight: 520)
			}
			.modelContainer(savedDevices)
			.defaultSize(width: 940, height: 680)
			.commandsRemoved()

			Window("About Pomology", id: "about") {
				AboutView()
					.windowStyle(roundsTopCorners: false)
					.frame(width: 440, height: 520)
					.environment(browser)
			}
			.windowResizability(.contentSize)
			.restorationBehavior(.disabled)
			.commandsRemoved()

			Settings {
				MacSettingsView()
					.windowStyle(roundsTopCorners: false)
					.modelContainer(savedDevices)
					.environment(browser)
			}
		#endif
	}
}
