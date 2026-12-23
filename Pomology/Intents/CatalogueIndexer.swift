import AppIntents
import CoreSpotlight
import Foundation
import OSLog

/// Puts the catalogue in Spotlight, so Siri can find devices, chips, parts, systems, events and betas by what they are.
@available(iOS 27.3, macOS 27.3, *)
nonisolated enum CatalogueIndexer {
	private static let versionKey = "spotlightIndexVersion"
	private static let logger = Logger(subsystem: "Pomology", category: "Spotlight")

	/// Indexes everything unless this build of the app already has. The data is in the app, so it only changes with a new build.
	static func indexIfNeeded() async {
		let version = currentVersion()
		guard UserDefaults.standard.string(forKey: versionKey) != version else { return }
		do {
			let count = try await indexAll()
			// Nothing downloaded yet means nothing was indexed, so don't mark it done. The next launch tries again.
			guard count > 0 else { return }
			UserDefaults.standard.set(version, forKey: versionKey)
		} catch {
			// indexAll has already logged each kind that failed and cleared the marker, so the next launch tries again.
			logger.error("Couldn't finish indexing the catalogue: \(error)")
		}
	}

	static let indexName = "Pomology"

	/// Thrown after every kind has been tried, when one or more failed.
	struct IncompleteIndex: Error, CustomStringConvertible {
		let failed: [String]
		var description: String { "failed to index \(failed.joined(separator: ", "))" }
	}

	/// Indexes every kind of entity, and one kind failing doesn't stop the rest. Returns how many entities were indexed. If any kind
	/// failed, it throws after trying all of them, and clears the done marker so the next launch indexes again.
	@discardableResult
	static func indexAll() async throws -> Int {
		let index = CSSearchableIndex(name: indexName)
		let catalogue = Catalogue.bundled
		var indexed = 0
		var failed: [String] = []

		func batch(_ name: String, _ entities: [some IndexedEntity]) async {
			guard !entities.isEmpty else { return }
			do {
				try await index.indexAppEntities(entities)
				indexed += entities.count
			} catch {
				logger.error("Couldn't index \(name): \(error)")
				failed.append(name)
			}
		}

		await SpotlightThumbnail.download(
			catalogue.devices.compactMap(\.imageAsset)
				+ catalogue.parts(in: PartEntity.indexedKinds).compactMap(\.imageAsset)
				+ catalogue.systems.compactMap(\.icon.asset)
				+ catalogue.events.compactMap(\.invite?.asset)
				+ catalogue.events.compactMap(\.icon?.asset)
				+ catalogue.confirmedEvents.compactMap(\.invite?.asset)
				+ catalogue.confirmedEvents.compactMap(\.icon?.asset)
		)

		await batch("devices", catalogue.devices.map(DeviceEntity.init))
		await batch("chips", catalogue.parts(.chip).map(ChipEntity.init))
		await batch("systems", catalogue.systems.map(OperatingSystemEntity.init))
		await batch("events", EventEntity.all(in: catalogue))
		await batch("parts", PartEntity.all(in: catalogue))
		await batch("betas", catalogue.betaTimelines.map(BetaTimelineEntity.init))
		await batch("glossary", GlossaryTermEntity.all(in: catalogue))

		if !failed.isEmpty {
			UserDefaults.standard.removeObject(forKey: versionKey)
			throw IncompleteIndex(failed: failed)
		}
		logger.info("Indexed \(indexed) catalogue entities")
		return indexed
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
