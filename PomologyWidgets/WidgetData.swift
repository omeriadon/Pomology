import Foundation

/// The catalogue files the widgets read, decoded with the app's own model types.
/// They come from the app group, so a widget shows whatever the app last downloaded, or the copy in the app before that.
/// Only the files a widget needs are read, so a refresh stays quick and small.
nonisolated enum WidgetData {
	private static var jsonFiles: [URL] {
		CatalogueFiles.current()
	}

	private static func decode<T: Decodable>(_: T.Type, filePrefix: String) -> [T] {
		let decoder = JSONDecoder()
		return jsonFiles
			.filter { $0.lastPathComponent.hasPrefix(filePrefix) }
			.compactMap { try? decoder.decode(T.self, from: Data(contentsOf: $0)) }
	}

	static func pastEvents() -> [PastEvent] {
		decode(PastEvent.self, filePrefix: "event-")
	}

	static func confirmedEvents() -> [ConfirmedEvent] {
		decode(ConfirmedEvent.self, filePrefix: "confirmed-")
	}

	static func upcomingEvents() -> [UpcomingEvent] {
		decode(UpcomingEvent.self, filePrefix: "upcoming-")
	}

	static func betaTimelines() -> [BetaTimeline] {
		decode(BetaTimeline.self, filePrefix: "betas-")
	}

	/// A device's file is named after its id.
	static func device(_ id: String) -> Device? {
		let name = "\(id).json"
		guard let file = jsonFiles.first(where: { $0.lastPathComponent == name }) else { return nil }
		return try? JSONDecoder().decode(Device.self, from: Data(contentsOf: file))
	}
}
