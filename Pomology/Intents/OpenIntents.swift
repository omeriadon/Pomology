import AppIntents
import Foundation

// These open something in the app. They're for Spotlight, and aren't tools: Siri answers from the data without opening the app.

@available(iOS 27.3, macOS 27.3, *)
struct OpenDeviceIntent: OpenIntent {
	static let title: LocalizedStringResource = "Open Device"
	static let description = IntentDescription("Opens a device's page in Pomology.")

	@Parameter(title: "Device", description: "The device to open.")
	var target: DeviceEntity

	@MainActor
	func perform() async throws -> some IntentResult {
		AppBridge.open(.device(target.id))
		return .result()
	}
}

@available(iOS 27.3, macOS 27.3, *)
struct OpenChipIntent: OpenIntent {
	static let title: LocalizedStringResource = "Open Chip"
	static let description = IntentDescription("Opens a chip's page in Pomology.")

	@Parameter(title: "Chip", description: "The chip to open.")
	var target: ChipEntity

	@MainActor
	func perform() async throws -> some IntentResult {
		AppBridge.open(.part(target.id))
		return .result()
	}
}

@available(iOS 27.3, macOS 27.3, *)
struct OpenOperatingSystemIntent: OpenIntent {
	static let title: LocalizedStringResource = "Open Operating System"
	static let description = IntentDescription("Opens an operating system's page in Pomology.")

	@Parameter(title: "Operating System", description: "The system to open.")
	var target: OperatingSystemEntity

	@MainActor
	func perform() async throws -> some IntentResult {
		AppBridge.open(.system(target.id))
		return .result()
	}
}

@available(iOS 27.3, macOS 27.3, *)
struct OpenEventIntent: OpenIntent {
	static let title: LocalizedStringResource = "Open Event"
	static let description = IntentDescription("Opens an Apple event's page in Pomology.")

	@Parameter(title: "Event", description: "The event to open.")
	var target: EventEntity

	@MainActor
	func perform() async throws -> some IntentResult {
		AppBridge.open(.event(target.id))
		return .result()
	}
}

@available(iOS 27.3, macOS 27.3, *)
struct OpenPartIntent: OpenIntent {
	static let title: LocalizedStringResource = "Open Part"
	static let description = IntentDescription("Opens a part's page in Pomology.")

	@Parameter(title: "Part", description: "The part to open.")
	var target: PartEntity

	@MainActor
	func perform() async throws -> some IntentResult {
		AppBridge.open(.part(target.id))
		return .result()
	}
}

@available(iOS 27.3, macOS 27.3, *)
struct OpenBetaTimelineIntent: OpenIntent {
	static let title: LocalizedStringResource = "Open Beta"
	static let description = IntentDescription("Opens an operating system update's betas in Pomology.")

	@Parameter(title: "Beta", description: "The update whose betas to open.")
	var target: BetaTimelineEntity

	@MainActor
	func perform() async throws -> some IntentResult {
		AppBridge.open(.betaTimeline(target.id))
		return .result()
	}
}

@available(iOS 27.3, macOS 27.3, *)
struct SearchCatalogueIntent: ShowInAppSearchResultsIntent {
	static let title: LocalizedStringResource = "Search Pomology"
	static let description = IntentDescription("Searches the Pomology catalogue.")
	static let searchScopes: [StringSearchScope] = [.general]

	@Parameter(title: "Criteria", description: "What to search for in Pomology.", requestValueDialog: "What would you like to search for?")
	var criteria: StringSearchCriteria

	@MainActor
	func perform() async throws -> some IntentResult {
		AppBridge.search(criteria.term)
		return .result()
	}
}
