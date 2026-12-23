import AppIntents

/// For Spotlight, the Action button and Shortcuts. Siri itself uses the tool intents, because any tool makes Siri ignore these.
@available(iOS 27.3, macOS 27.3, *)
nonisolated struct PomologyShortcuts: AppShortcutsProvider {
	static var appShortcuts: [AppShortcut] {
		AppShortcut(
			intent: NextEventIntent(),
			phrases: [
				"What's the next event in \(.applicationName)",
				"When is the next Apple event in \(.applicationName)",
			],
			shortTitle: "Next Event",
			systemImageName: "calendar"
		)
		AppShortcut(
			intent: ListMyDevicesIntent(),
			phrases: [
				"List my devices in \(.applicationName)",
				"What devices do I own in \(.applicationName)",
			],
			shortTitle: "My Devices",
			systemImageName: "checkmark.seal"
		)
		AppShortcut(
			intent: IdentifyDeviceIntent(),
			phrases: ["Identify a device in \(.applicationName)"],
			shortTitle: "Identify Device",
			systemImageName: "magnifyingglass"
		)
		AppShortcut(
			intent: GetSpecIntent(),
			phrases: ["Look up a spec of \(\.$device) in \(.applicationName)"],
			shortTitle: "Get Spec",
			systemImageName: "list.bullet.rectangle"
		)
		AppShortcut(
			intent: LatestBetaIntent(),
			phrases: ["What's the latest \(\.$system) beta in \(.applicationName)"],
			shortTitle: "Latest Beta",
			systemImageName: "hammer"
		)
		AppShortcut(
			intent: OpenDeviceIntent(),
			phrases: ["Open \(\.$target) in \(.applicationName)"],
			shortTitle: "Open Device",
			systemImageName: "iphone"
		)
		AppShortcut(
			intent: WatchKeynoteIntent(),
			phrases: ["Watch \(\.$event) in \(.applicationName)"],
			shortTitle: "Watch Keynote",
			systemImageName: "play.rectangle"
		)
		AppShortcut(
			intent: SearchCatalogueIntent(),
			phrases: [
				"Search \(.applicationName)",
				"Search in \(.applicationName)",
			],
			shortTitle: "Search",
			systemImageName: "magnifyingglass"
		)
	}
}
