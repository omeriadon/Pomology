import SwiftData
import SwiftUI

@main struct MyApp: App {
	@State private var browser = Browser()
	/// Syncs through iCloud. Every window has to share this one, or they'd sync separately.
	private let savedDevices: ModelContainer = {
		do {
			return try ModelContainer(for: SavedDevice.self)
		} catch {
			fatalError("Couldn't open saved devices: \(error)")
		}
	}()

	init() {
		#if os(macOS)
		NSWindow.allowsAutomaticWindowTabbing = false
		#endif
	}

	var body: some Scene {
		WindowGroup {
			RootView()
				.windowStyle()
				.environment(browser)
		}
		.modelContainer(savedDevices)
		#if os(macOS)
		.defaultSize(width: 1100, height: 720)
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
			SettingsView()
				.frame(width: 440, height: 560)
				.modelContainer(savedDevices)
		}
		#endif
	}
}
