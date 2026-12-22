import Foundation

/// The catalogue files the widgets read, decoded with the app's own model types.
/// They come from the app group, so a widget shows whatever the app last downloaded, or the copy in the app before that.
/// Only the files a widget needs are read, so a refresh stays quick and small.
nonisolated enum WidgetData {
	/// The downloaded files. Listing them reads and checks every one, so a refresh asks once and passes the list on.
	static func files() -> [URL] {
		CatalogueFiles.current()
	}

	private static func decode<T: Decodable>(_: T.Type, filePrefix: String, in files: [URL]) -> [T] {
		let decoder = JSONDecoder()
		return files
			.filter { $0.lastPathComponent.hasPrefix(filePrefix) }
			.compactMap { try? decoder.decode(T.self, from: Data(contentsOf: $0)) }
	}

	static func pastEvents(in files: [URL]) -> [PastEvent] {
		decode(PastEvent.self, filePrefix: "event-", in: files)
	}

	static func confirmedEvents(in files: [URL]) -> [ConfirmedEvent] {
		decode(ConfirmedEvent.self, filePrefix: "confirmed-", in: files)
	}

	static func upcomingEvents(in files: [URL]) -> [UpcomingEvent] {
		decode(UpcomingEvent.self, filePrefix: "upcoming-", in: files)
	}

	static func betaTimelines() -> [BetaTimeline] {
		decode(BetaTimeline.self, filePrefix: "betas-", in: files())
	}

	/// A device's file is named after its id.
	static func device(_ id: String, in files: [URL]) -> Device? {
		let name = "\(id).json"
		guard let file = files.first(where: { $0.lastPathComponent == name }) else { return nil }
		return try? JSONDecoder().decode(Device.self, from: Data(contentsOf: file))
	}
}
