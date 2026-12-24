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
	case environmentCollection(EnvironmentCollection)
	case leadership(LeadershipRoster)
	case service(Service)
	case repairPrices(RepairPrices)
	/// A file with no kind, or one the app doesn't know. The app leaves it out.
	case other

	static func decode(_ data: Data, using decoder: JSONDecoder = JSONDecoder()) throws -> CatalogueRecord {
		try decoder.decode(Reader.self, from: data).record
	}

	/// Reads the kind and then the rest from the same parsed file, so it's only parsed once.
	private struct Reader: Decodable {
		let record: CatalogueRecord

		private enum CodingKeys: String, CodingKey { case kind }

		init(from decoder: any Decoder) throws {
			let kind = try decoder.container(keyedBy: CodingKeys.self).decodeIfPresent(String.self, forKey: .kind)
			record = switch kind {
				case "properties": try .properties(PropertyList(from: decoder))
				case "device": try .device(Device(from: decoder))
				case "part": try .part(Part(from: decoder))
				case "system": try .system(OperatingSystem(from: decoder))
				case "event": try .event(PastEvent(from: decoder))
				case "confirmedEvent": try .confirmedEvent(ConfirmedEvent(from: decoder))
				case "upcomingEvent": try .upcomingEvent(UpcomingEvent(from: decoder))
				case "betaTimeline": try .betaTimeline(BetaTimeline(from: decoder))
				case "glossary": try .glossary(GlossaryPage(from: decoder))
				case "wordOfTheDay": try .wordOfTheDay(WordOfTheDay(from: decoder))
				case "wallpaperCollection": try .wallpaperCollection(WallpaperCollection(from: decoder))
				case "environmentCollection": try .environmentCollection(EnvironmentCollection(from: decoder))
				case "leadership": try .leadership(LeadershipRoster(from: decoder))
				case "service": try .service(Service(from: decoder))
				case "repairPrices": try .repairPrices(RepairPrices(from: decoder))
				default: .other
			}
		}
	}
}
