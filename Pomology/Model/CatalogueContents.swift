import Foundation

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
	var leadership: [LeadershipRoster] = []
	/// The files the app can't read, in the order it tries them. The app logs each one; the check stops the build.
	var unreadable: [(file: URL, error: any Error)] = []
	/// Files with no kind, or a kind the app doesn't know. The app leaves them out.
	var unknown: [URL] = []

	init(files: [URL]) {
		for (file, result) in zip(files, Self.read(files)) {
			do {
				switch try result.get() {
					case let .properties(list): self.list = list
					case let .device(device): devices.append(device)
					case let .part(part): parts[part.id] = part
					case let .system(system): systems.append(system)
					case let .event(event): events.append(event)
					case let .confirmedEvent(event): confirmedEvents.append(event)
					case let .upcomingEvent(event): upcomingEvents.append(event)
					case let .betaTimeline(timeline): betaTimelines.append(timeline)
					case let .glossary(page): glossary.append(page)
					case let .wordOfTheDay(list): wordOfTheDay = list
					case let .wallpaperCollection(collection): wallpaperCollections.append(collection)
					case let .leadership(roster): leadership.append(roster)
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
					try CatalogueRecord.decode(Data(contentsOf: files[index]))
				})
			}
			count = files.count
		}
	}
}
