import SwiftData
import SwiftUI

@main struct MyApp: App {
	@State private var browser = Browser()
	/// Syncs through iCloud. Every window has to share this one, or they'd sync separately.
	private let savedDevices: ModelContainer = {
		do {
			return try ModelContainer(for: SavedDevice.self, configurations: ModelConfiguration("Pomology"))
		} catch {
			// The catalogue still works without saved devices, so don't crash over them.
			let temporary = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
			return try! ModelContainer(for: SavedDevice.self, configurations: temporary)
		}
	}()

	init() {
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
				.environment(browser)
			#if os(macOS)
				.frame(minWidth: 941, minHeight: 589)
			#endif
		}
		.modelContainer(savedDevices)
		#if os(macOS)
			.defaultSize(width: 1100, height: 720)
			.windowResizability(.contentMinSize)
		#endif

		WindowGroup("Device", id: "device", for: String.self) { $deviceID in
			NavigationStack {
				if let deviceID {
					DestinationView(route: .device(deviceID))
						.navigationDestination(for: Route.self, destination: { DestinationView(route: $0) })
				}
			}
			.windowStyle()
			.environment(browser)
		}
		.modelContainer(savedDevices)
		#if os(macOS)
			.defaultSize(width: 620, height: 760)
		#endif

		#if os(macOS)
			Settings {
				MacSettingsView()
					.windowStyle()
					.modelContainer(savedDevices)
			}
		#endif
	}
}
