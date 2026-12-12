import SwiftData
import SwiftUI

@main struct MyApp: App {
	@State private var browser = Browser()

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
		.modelContainer(for: SavedDevice.self)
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
		.modelContainer(for: SavedDevice.self)
		#if os(macOS)
		.defaultSize(width: 620, height: 760)
		#endif

		#if os(macOS)
		Settings {
			SettingsView()
				.frame(width: 440, height: 560)
				.modelContainer(for: SavedDevice.self)
		}
		#endif
	}
}
