import Foundation

/// One file of the bundled catalogue, decoded with the types the app shows.
/// `CatalogueContents` reads every file with this, and so does `Tools/check_catalogue.swift`,
/// so a file the app can't read stops the build before it reaches the app.
nonisolated enum CatalogueRecord: Sendable {
	case properties(PropertyList)
	case device(Device)
	case part(Part)
	case system(OperatingSystem)
	case event(PastEvent)
	case confirmedEvent(ConfirmedEvent)
	case upcomingEvent(UpcomingEvent)
	case betaTimeline(BetaTimeline)
	case glossary(GlossaryPage)
	case wordOfTheDay(WordOfTheDay)
	case wallpaperCollection(WallpaperCollection)
	case leadership(LeadershipRoster)
	/// A file with no kind, or one the app doesn't know. The app leaves it out.
	case other

	static func decode(_ data: Data, using decoder: JSONDecoder = JSONDecoder()) throws -> CatalogueRecord {
		struct Header: Decodable { let kind: String? }
		switch try decoder.decode(Header.self, from: data).kind {
			case "properties": return try .properties(decoder.decode(PropertyList.self, from: data))
			case "device": return try .device(decoder.decode(Device.self, from: data))
			case "part": return try .part(decoder.decode(Part.self, from: data))
			case "system": return try .system(decoder.decode(OperatingSystem.self, from: data))
			case "event": return try .event(decoder.decode(PastEvent.self, from: data))
			case "confirmedEvent": return try .confirmedEvent(decoder.decode(ConfirmedEvent.self, from: data))
			case "upcomingEvent": return try .upcomingEvent(decoder.decode(UpcomingEvent.self, from: data))
			case "betaTimeline": return try .betaTimeline(decoder.decode(BetaTimeline.self, from: data))
			case "glossary": return try .glossary(decoder.decode(GlossaryPage.self, from: data))
			case "wordOfTheDay": return try .wordOfTheDay(decoder.decode(WordOfTheDay.self, from: data))
			case "wallpaperCollection": return try .wallpaperCollection(decoder.decode(WallpaperCollection.self, from: data))
			case "leadership": return try .leadership(decoder.decode(LeadershipRoster.self, from: data))
			default: return .other
		}
	}
}
