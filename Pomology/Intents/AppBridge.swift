import AppIntents
import CoreSpotlight
import Defaults
import Foundation
import OSLog
import SwiftData

/// The one SwiftData container for saved devices and comparisons. The app and its intents share it, so Siri's changes show in the window
/// and iCloud never sees two stores with the same name.
enum PomologyStore {
	static let container: ModelContainer = {
		do {
			return try ModelContainer(for: SavedDevice.self, OwnedColour.self, SavedComparison.self, configurations: ModelConfiguration("Pomology"))
		} catch {
			// The catalogue still works without saved devices, so don't crash over them.
			let temporary = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
			return try! ModelContainer(for: SavedDevice.self, OwnedColour.self, SavedComparison.self, configurations: temporary)
		}
	}()
}

/// How intents reach the running app's navigation.
enum AppBridge {
	/// Set once by the app at launch.
	static var browser: Browser?

	static func open(_ route: Route) {
		browser?.open(route, in: .bundled)
	}

	/// Shows these devices side by side on the Compare screen. They have to be one kind of device, and at most `Browser.maximumCompared`.
	static func compare(_ devices: [Device]) {
		guard let browser, let category = devices.first?.deviceCategory else { return }
		browser.clearCompared(for: category)
		for device in devices.prefix(Browser.maximumCompared) where device.category == category.rawValue {
			browser.toggleCompared(device)
		}
		browser.showDevices(category)
		Defaults[.devicesMode] = .compare
	}
}

/// Puts the catalogue in Spotlight, so Siri can find devices, chips, parts, systems, events and betas by what they are.
nonisolated enum CatalogueIndexer {
	private static let versionKey = "spotlightIndexVersion"

	/// Indexes everything unless this build of the app already has. The data is in the app, so it only changes with a new build.
	static func indexIfNeeded() async {
		let version = currentVersion()
		guard UserDefaults.standard.string(forKey: versionKey) != version else { return }
		do {
			try await indexAll()
			UserDefaults.standard.set(version, forKey: versionKey)
		} catch {
			Logger(subsystem: "Pomology", category: "Spotlight").error("Couldn't index the catalogue: \(error)")
		}
	}

	static let indexName = "Pomology"

	static func indexAll() async throws {
		let index = CSSearchableIndex(name: indexName)
		let catalogue = Catalogue.bundled
		try await index.indexAppEntities(catalogue.devices.map(DeviceEntity.init))
		try await index.indexAppEntities(catalogue.parts(.chip).map(ChipEntity.init))
		try await index.indexAppEntities(catalogue.systems.map(OperatingSystemEntity.init))
		try await index.indexAppEntities(EventEntity.all(in: catalogue))
		try await index.indexAppEntities(PartEntity.all(in: catalogue))
		try await index.indexAppEntities(catalogue.betaTimelines.map(BetaTimelineEntity.init))
		try await index.indexAppEntities(GlossaryTermEntity.all(in: catalogue))
	}

	/// The app's version and when its code was built, which is what the catalogue inside it goes with.
	private static func currentVersion() -> String {
		let info = Bundle.main.infoDictionary ?? [:]
		let short = info["CFBundleShortVersionString"] as? String ?? ""
		let build = info["CFBundleVersion"] as? String ?? ""
		let built = Bundle.main.executableURL
			.flatMap { try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate }
			.map { String(Int($0.timeIntervalSince1970)) } ?? ""
		return [short, build, built].joined(separator: "/")
	}
}
