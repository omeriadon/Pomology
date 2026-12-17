import SwiftData
import SwiftUI

@main struct MyApp: App {
	@State private var browser = Browser()
	@State private var library: SavedLibrary
	/// Syncs through iCloud. Every window has to share this one, or they'd sync separately.
	private let savedDevices: ModelContainer = {
		do {
			return try ModelContainer(for: SavedDevice.self, OwnedColour.self, configurations: ModelConfiguration("Pomology"))
		} catch {
			// The catalogue still works without saved devices, so don't crash over them.
			let temporary = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
			return try! ModelContainer(for: SavedDevice.self, OwnedColour.self, configurations: temporary)
		}
	}()

	init() {
		_library = State(initialValue: SavedLibrary(context: savedDevices.mainContext))
		#if os(macOS)
			NSWindow.allowsAutomaticWindowTabbing = false
		#endif
		// Reads the catalogue and its photos off the main thread, so they're ready before a screen asks for them.
		Task.detached(priority: .userInitiated) {
			await ImageStore.shared.preload(Catalogue.bundled.imageURLs)
		}
	}

	var body: some Scene {
		WindowGroup {
			RootView()
				.windowStyle()
				.followsSavedDevices()
				.environment(browser)
				.environment(library)
			#if os(macOS)
				.frame(minWidth: 941, minHeight: 589)
			#endif
		}
		.modelContainer(savedDevices)
		#if os(macOS)
			.defaultSize(width: 1100, height: 720)
			.windowResizability(.contentMinSize)
			.commands {
				CommandGroup(replacing: .appInfo) {
					AboutCommand()
					EventsCommand()
					BetasCommand()
				}
			}
		#endif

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
			// The Mac has no More section, so Events opens from the app menu, like About.
			Window("Events", id: "events") {
				NavigationStack {
					EventsView()
						.navigationDestination(for: Route.self, destination: { DestinationView(route: $0) })
				}
				.windowStyle()
				.followsSavedDevices()
				.environment(browser)
				.environment(library)
				.frame(minWidth: 420, minHeight: 480)
			}
			.modelContainer(savedDevices)
			.defaultSize(width: 760, height: 820)
			.commandsRemoved()

			// Beta Timelines opens from the app menu too.
			Window("Beta Timelines", id: "betas") {
				NavigationStack {
					BetasView()
						.navigationDestination(for: Route.self, destination: { DestinationView(route: $0) })
				}
				.windowStyle()
				.followsSavedDevices()
				.environment(browser)
				.environment(library)
				.frame(minWidth: 420, minHeight: 480)
			}
			.modelContainer(savedDevices)
			.defaultSize(width: 620, height: 760)
			.commandsRemoved()

			Window("About Pomology", id: "about") {
				AboutView()
					.windowStyle()
					.frame(width: 440, height: 520)
			}
			.windowResizability(.contentSize)
			.restorationBehavior(.disabled)
			.commandsRemoved()

			Settings {
				MacSettingsView()
					.windowStyle(roundsTopCorners: false)
					.modelContainer(savedDevices)
			}
		#endif
	}
}
