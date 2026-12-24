import Foundation
import os

/// Every file of the downloaded catalogue, read with the types the app shows.
/// `Catalogue` uses this for each download, and so does `Tools/check_catalogue.swift`,
/// so the check runs the app's own reading code instead of a copy of it.
nonisolated struct CatalogueContents {
	/// The one property list. A second one replaces the first, which the validator rules out.
	var list = PropertyList(sections: [], properties: [])
	var devices: [Device] = []
	var parts: [String: Part] = [:]
	var systems: [OperatingSystem] = []
	var events: [PastEvent] = []
	var confirmedEvents: [ConfirmedEvent] = []
	var upcomingEvents: [UpcomingEvent] = []
	var betaTimelines: [BetaTimeline] = []
	var glossary: [GlossaryPage] = []
	var wordOfTheDay: WordOfTheDay?
	var wallpaperCollections: [WallpaperCollection] = []
	var environments: [VisionEnvironment] = []
	var leadership: [LeadershipRoster] = []
	var services: [Service] = []
	var repairs: [RepairPrices] = []
	/// The files the app can't read, in the order it tries them. The app logs each one; the check stops the build.
	var unreadable: [(file: URL, error: any Error)] = []
	/// Files with no kind, or a kind the app doesn't know. The app leaves them out.
	var unknown: [URL] = []

	init(files: [URL]) {
		let files = CatalogueTranslation.load(from: files)
		for (file, result) in zip(files, Self.read(files)) {
			do {
				switch try result.get() {
					case let .properties(list): self.list = list
					case let .device(device): devices.append(device.cleared)
					case let .part(part): if let part = part.cleared { parts[part.id] = part }
					case let .system(system): systems.append(system.cleared)
					case let .event(event): events.append(event.cleared)
					case let .confirmedEvent(event): confirmedEvents.append(event.cleared)
					case let .upcomingEvent(event): upcomingEvents.append(event)
					case let .betaTimeline(timeline): betaTimelines.append(timeline)
					case let .glossary(page): glossary.append(page)
					case let .wordOfTheDay(list): wordOfTheDay = list
					case let .wallpaperCollection(collection): if Cleared.section(.wallpapers) { wallpaperCollections.append(collection) }
					case let .environmentCollection(collection): if Cleared.section(.environments) { environments += collection.environments }
					case let .leadership(roster): leadership.append(roster)
					case let .service(service): services.append(service.cleared)
					case let .repairPrices(prices): repairs.append(prices)
					case .other: unknown.append(file)
				}
			} catch {
				unreadable.append((file, error))
			}
		}
	}

	/// Reads the files on every core, in the order given. There are hundreds, and the app can't show anything until they're read.
	private static func read(_ files: [URL]) -> [Result<CatalogueRecord, any Error>] {
		[Result<CatalogueRecord, any Error>](unsafeUninitializedCapacity: files.count) { buffer, count in
			// Each index is written once, by one thread.
			nonisolated(unsafe) let slots = buffer
			DispatchQueue.concurrentPerform(iterations: files.count) { index in
				slots.initializeElement(at: index, to: Result {
					try CatalogueRecord.decode(CatalogueTranslation.apply(to: Data(contentsOf: files[index])))
				})
			}
			count = files.count
		}
	}
}

/// French and Italian for the catalogue's own text, read from the `translation` files downloaded with the basics.
/// Text is looked up by the whole English string, so anything not in the table stays in English.
nonisolated enum CatalogueTranslation {
	private static let table = OSAllocatedUnfairLock(initialState: [String: String]())

	/// Fields that are only ever shown, so replacing them can't change how the app sorts, filters or matches.
	/// Spec values aren't among them: the app compares those, so they're translated as they're shown.
	private static let proseKeys: Set<String> = [
		"additionalDetails", "bio", "caption", "committees", "definition", "department", "description", "education",
		"galleryAlt", "help", "note", "notes", "role", "subtitle", "summary", "text", "title",
	]

	/// Quoted or cited text, which stays as its source wrote it.
	private static let sourceKeys: Set<String> = ["evidence", "sources", "wikipedia"]

	private struct File: Decodable {
		let strings: [String: String]
	}

	/// The text in the app's language, or the text itself when there's no translation.
	static func text(_ english: String) -> String {
		table.withLock { $0[english] } ?? english
	}

	/// Loads the table for the app's language, and returns the files that aren't translations.
	static func load(from files: [URL]) -> [URL] {
		let language = Bundle.main.preferredLocalizations.first?.prefix(2) ?? "en"
		var others: [URL] = []
		for file in files {
			guard file.lastPathComponent.hasPrefix("translation-") else {
				others.append(file)
				continue
			}
			guard file.lastPathComponent == "translation-\(language).json",
			      let data = try? Data(contentsOf: file),
			      let translation = try? JSONDecoder().decode(File.self, from: data)
			else { continue }
			table.withLock { $0 = translation.strings }
		}
		return others
	}

	/// A catalogue file with its prose translated. English gets the file back untouched.
	static func apply(to data: Data) throws -> Data {
		let strings = table.withLock { $0 }
		guard !strings.isEmpty else { return data }
		let json = try JSONSerialization.jsonObject(with: data)
		return try JSONSerialization.data(withJSONObject: translate(json, key: "", in: strings))
	}

	private static func translate(_ value: Any, key: String, in strings: [String: String]) -> Any {
		switch value {
			case let object as [String: Any]:
				var result: [String: Any] = [:]
				for (name, child) in object {
					if sourceKeys.contains(name) {
						result[name] = child
					} else if key == "additionalDetails" {
						result[strings[name] ?? name] = translate(child, key: key, in: strings)
					} else if key == "specs" {
						result[name] = translateSpec(child, in: strings)
					} else {
						result[name] = translate(child, key: name, in: strings)
					}
				}
				return result
			case let array as [Any]:
				return array.map { translate($0, key: key, in: strings) }
			case let string as String where proseKeys.contains(key):
				return strings[string] ?? string
			default:
				return value
		}
	}

	/// Only a spec's note is translated here.
	private static func translateSpec(_ value: Any, in strings: [String: String]) -> Any {
		guard var spec = value as? [String: Any], let note = spec["note"] as? String else { return value }
		spec["note"] = strings[note] ?? note
		return spec
	}
}
