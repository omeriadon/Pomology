import AppIntents
import CoreSpotlight
import Foundation
import UniformTypeIdentifiers

nonisolated func matches(_ text: String, _ query: String) -> Bool {
	FuzzyTextSearch.matches([text], query: query)
}

// MARK: Chip

/// A chip Apple designed, such as the A18 Pro or the M5.
@available(iOS 27.3, macOS 27.3, *)
struct ChipEntity: IndexedEntity {
	static let typeDisplayRepresentation: TypeDisplayRepresentation = "Apple Chip"
	static let defaultQuery = ChipQuery()

	let id: String

	@EntityProperty(title: "Name", description: "The chip's name, such as A18 Pro, M5 Max or S10.")
	var name: String

	@EntityProperty(title: "Summary", description: "A short description of what the chip is and which devices use it.")
	var summary: String

	@EntityProperty(title: "CPU Cores", description: "How many CPU cores the chip has, as a whole number. Empty when the chip comes in versions with different counts, or the catalogue doesn't know.")
	var cpuCores: Int?

	@EntityProperty(title: "GPU Cores", description: "How many GPU cores the chip has, as a whole number. Empty when the chip comes in versions with different counts, or the catalogue doesn't know.")
	var gpuCores: Int?

	@EntityProperty(title: "Neural Engine", description: "A description of the chip's Neural Engine, such as 16-core. Empty when the catalogue doesn't know.")
	var neuralEngine: String?

	var displayRepresentation: DisplayRepresentation {
		DisplayRepresentation(title: "\(name)", subtitle: "Apple Chip", image: .init(systemName: "cpu"))
	}

	init(_ part: Part) {
		id = part.id
		name = part.name
		summary = part.summary
		cpuCores = part.specs["cpuCores"]?.value.number.map { Int($0) }
		gpuCores = part.specs["gpuCores"]?.value.number.map { Int($0) }
		neuralEngine = part.specs["neuralEngine"]?.value.string
	}

	var attributeSet: CSSearchableItemAttributeSet {
		let attributes = defaultAttributeSet
		attributes.displayName = name
		attributes.title = name
		attributes.contentType = UTType.content.identifier
		attributes.keywords = [name, "chip", "processor"]
		attributes.contentDescription = summary
		return attributes
	}
}

@available(iOS 27.3, macOS 27.3, *)
nonisolated struct ChipQuery: EntityStringQuery, IndexedEntityQuery {
	func entities(for identifiers: [String]) async throws -> [ChipEntity] {
		let catalogue = Catalogue.bundled
		return identifiers.compactMap { id in
			catalogue.parts[id].flatMap { $0.type == .chip ? ChipEntity($0) : nil }
		}
	}

	func entities(matching string: String) async throws -> [ChipEntity] {
		Catalogue.bundled.parts(.chip).filter { matches($0.name, string) }.map(ChipEntity.init)
	}

	func suggestedEntities() async throws -> [ChipEntity] {
		Catalogue.bundled.parts(.chip).map(ChipEntity.init)
	}

	func reindexEntities(for identifiers: [String], indexDescription _: CSSearchableIndexDescription) async throws {
		try await CSSearchableIndex(name: CatalogueIndexer.indexName).indexAppEntities(entities(for: identifiers))
	}

	func reindexAllEntities(indexDescription _: CSSearchableIndexDescription) async throws {
		try await CatalogueIndexer.indexAll()
	}
}

// MARK: Operating system

/// One major version of Apple's software, such as iOS 27 or macOS 26 Tahoe.
@available(iOS 27.3, macOS 27.3, *)
struct OperatingSystemEntity: IndexedEntity {
	static let typeDisplayRepresentation: TypeDisplayRepresentation = "Operating System"
	static let defaultQuery = OperatingSystemQuery()

	let id: String

	@EntityProperty(title: "Name", description: "The system's name and major version, such as iOS 27 or macOS 15 Sequoia.")
	var name: String

	@EntityProperty(title: "Platform", description: "Which Apple platform it runs on: iOS, iPadOS, macOS, watchOS, tvOS or visionOS.")
	var platform: String

	@EntityProperty(title: "Version", description: "The major version number, such as 27, without any point release.")
	var version: String

	@EntityProperty(title: "Announced", description: "The day Apple announced it, in Australia. Empty when the catalogue doesn't know.")
	var announced: Date?

	@EntityProperty(title: "Released", description: "The day Apple released it to the public, in Australia. Empty when the catalogue doesn't know.")
	var released: Date?

	private let photo: String?

	var displayRepresentation: DisplayRepresentation {
		DisplayRepresentation(title: "\(name)", subtitle: "\(subtitle)", image: SpotlightThumbnail.image(for: photo, symbol: "gearshape.2"))
	}

	private var subtitle: String {
		if let released { "Released \(released.formatted(date: .abbreviated, time: .omitted))" } else { "Operating system" }
	}

	init(_ system: OperatingSystem) {
		id = system.id
		photo = system.icon.asset
		name = system.title
		platform = system.platform.rawValue
		version = system.key.number
		announced = CatalogueDates.date(system.introduced.value.string)
		released = CatalogueDates.date(system.released.value.string)
	}

	var attributeSet: CSSearchableItemAttributeSet {
		let attributes = defaultAttributeSet
		attributes.displayName = name
		attributes.title = name
		attributes.contentType = UTType.content.identifier
		attributes.keywords = [name, platform, "\(platform) \(version)", "operating system", "software update"]
		attributes.contentDescription = subtitle
		attributes.thumbnailData = SpotlightThumbnail.data(for: photo)
		return attributes
	}
}

@available(iOS 27.3, macOS 27.3, *)
nonisolated struct OperatingSystemQuery: EntityStringQuery, IndexedEntityQuery {
	func entities(for identifiers: [String]) async throws -> [OperatingSystemEntity] {
		let catalogue = Catalogue.bundled
		return identifiers.compactMap { catalogue.system($0).map(OperatingSystemEntity.init) }
	}

	func entities(matching string: String) async throws -> [OperatingSystemEntity] {
		Catalogue.bundled.systems.filter { matches($0.title, string) }.map(OperatingSystemEntity.init)
	}

	func suggestedEntities() async throws -> [OperatingSystemEntity] {
		Catalogue.bundled.systems.map(OperatingSystemEntity.init)
	}

	func reindexEntities(for identifiers: [String], indexDescription _: CSSearchableIndexDescription) async throws {
		try await CSSearchableIndex(name: CatalogueIndexer.indexName).indexAppEntities(entities(for: identifiers))
	}

	func reindexAllEntities(indexDescription _: CSSearchableIndexDescription) async throws {
		try await CatalogueIndexer.indexAll()
	}
}

// MARK: Event

/// An Apple event or announcement: one that has happened, or one that's only expected.
@available(iOS 27.3, macOS 27.3, *)
struct EventEntity: IndexedEntity {
	static let typeDisplayRepresentation: TypeDisplayRepresentation = "Apple Event"
	static let defaultQuery = EventQuery()

	let id: String

	@EntityProperty(title: "Title", description: "What the event is known for, such as the products it announced.")
	var title: String

	@EntityProperty(title: "Expected", description: "True when the event hasn't happened and the date and products are only expected, not announced by Apple.")
	var isExpected: Bool

	@EntityProperty(title: "Date", description: "When it happened, such as 9 Sep 2025, or when it's expected, such as March 2027, Q1 2027 or 2027.")
	var dateText: String

	@EntityProperty(title: "Format", description: "Whether Apple announced it with a Keynote presentation or only press releases. Empty when unknown.")
	var format: String?

	@EntityProperty(title: "Summary", description: "A short summary of what was or is expected to be announced.")
	var summary: String?

	private let photo: String?

	var displayRepresentation: DisplayRepresentation {
		DisplayRepresentation(
			title: "\(title)",
			subtitle: "\(isExpected ? "Expected " : "")\(dateText)",
			image: SpotlightThumbnail.image(for: photo, symbol: "calendar")
		)
	}

	init(_ event: PastEvent) {
		id = event.id
		photo = event.invite?.asset
		title = event.title
		isExpected = false
		dateText = CatalogueDates.title(event.day)
		format = event.format.title
		summary = event.summary
	}

	init(_ event: ConfirmedEvent) {
		id = event.id
		photo = event.invite?.asset
		title = event.title
		isExpected = false
		dateText = CatalogueDates.title(event.day)
		format = event.format.title
		summary = event.summary
	}

	init(_ event: UpcomingEvent) {
		id = event.id
		photo = nil
		title = event.title
		isExpected = true
		dateText = CatalogueDates.title(event.date)
		format = event.format?.title
		summary = event.summary
	}

	static func all(in catalogue: Catalogue) -> [EventEntity] {
		catalogue.confirmedEvents.map { EventEntity($0) } + catalogue.events.map { EventEntity($0) } + catalogue.upcomingEvents.map { EventEntity($0) }
	}

	static func find(_ id: String, in catalogue: Catalogue) -> EventEntity? {
		if let event = catalogue.event(id) { return EventEntity(event) }
		if let event = catalogue.confirmedEvent(id) { return EventEntity(event) }
		return catalogue.upcomingEvent(id).map { EventEntity($0) }
	}

	var attributeSet: CSSearchableItemAttributeSet {
		let attributes = defaultAttributeSet
		attributes.displayName = title
		attributes.title = title
		attributes.contentType = UTType.content.identifier
		attributes.keywords = [title, dateText, "Apple event", isExpected ? "expected" : "announced"]
		attributes.contentDescription = summary
		attributes.thumbnailData = SpotlightThumbnail.data(for: photo)
		return attributes
	}
}

@available(iOS 27.3, macOS 27.3, *)
nonisolated struct EventQuery: EntityStringQuery, IndexedEntityQuery {
	func entities(for identifiers: [String]) async throws -> [EventEntity] {
		let catalogue = Catalogue.bundled
		return identifiers.compactMap { EventEntity.find($0, in: catalogue) }
	}

	func entities(matching string: String) async throws -> [EventEntity] {
		EventEntity.all(in: .bundled).filter { matches("\($0.title) \($0.dateText)", string) }
	}

	func suggestedEntities() async throws -> [EventEntity] {
		EventEntity.all(in: .bundled)
	}

	func reindexEntities(for identifiers: [String], indexDescription _: CSSearchableIndexDescription) async throws {
		try await CSSearchableIndex(name: CatalogueIndexer.indexName).indexAppEntities(entities(for: identifiers))
	}

	func reindexAllEntities(indexDescription _: CSSearchableIndexDescription) async throws {
		try await CatalogueIndexer.indexAll()
	}
}

// MARK: Part

/// A part that isn't a chip, such as a watch band, Magic Keyboard, Apple Pencil, AirTag, display or modem.
@available(iOS 27.3, macOS 27.3, *)
struct PartEntity: IndexedEntity {
	static let typeDisplayRepresentation: TypeDisplayRepresentation = "Apple Part"
	static let defaultQuery = PartQuery()

	/// Every kind of part except chips, which have their own `ChipEntity`.
	static let indexedKinds: [Part.Kind] = Part.Kind.allCases.filter { $0 != .chip }

	let id: String

	@EntityProperty(title: "Name", description: "The part's name, such as Sport Band, Magic Keyboard or AirTag.")
	var name: String

	@EntityProperty(title: "Kind", description: "What kind of part it is, such as Watch Bands, Apple Pencils, AirTags, Displays or Modems.")
	var kind: String

	@EntityProperty(title: "Summary", description: "A short description of what the part is.")
	var summary: String

	@EntityProperty(title: "Release Date", description: "The day it went on sale in Australia, for parts sold on their own. Empty when the catalogue doesn't know.")
	var releaseDate: Date?

	private let symbol: String
	private let photo: String?

	var displayRepresentation: DisplayRepresentation {
		DisplayRepresentation(title: "\(name)", subtitle: "\(kind)", image: SpotlightThumbnail.image(for: photo, symbol: symbol))
	}

	init(_ part: Part) {
		id = part.id
		symbol = part.type.symbol
		photo = part.imageAsset
		name = part.name
		kind = part.type.title
		summary = part.summary
		releaseDate = CatalogueDates.date(part.released)
	}

	static func all(in catalogue: Catalogue) -> [PartEntity] {
		catalogue.parts(in: indexedKinds).map(PartEntity.init)
	}

	var attributeSet: CSSearchableItemAttributeSet {
		let attributes = defaultAttributeSet
		attributes.displayName = name
		attributes.title = name
		attributes.contentType = UTType.content.identifier
		attributes.keywords = [name, kind, "Apple part", "accessory"]
		attributes.contentDescription = summary
		attributes.thumbnailData = SpotlightThumbnail.data(for: photo)
		return attributes
	}
}

@available(iOS 27.3, macOS 27.3, *)
nonisolated struct PartQuery: EntityStringQuery, IndexedEntityQuery {
	func entities(for identifiers: [String]) async throws -> [PartEntity] {
		let catalogue = Catalogue.bundled
		return identifiers.compactMap { id in
			catalogue.parts[id].flatMap { part in PartEntity.indexedKinds.contains(part.type) ? PartEntity(part) : nil }
		}
	}

	func entities(matching string: String) async throws -> [PartEntity] {
		PartEntity.all(in: .bundled).filter { matches("\($0.name) \($0.kind)", string) }
	}

	func suggestedEntities() async throws -> [PartEntity] {
		PartEntity.all(in: .bundled)
	}

	func reindexEntities(for identifiers: [String], indexDescription _: CSSearchableIndexDescription) async throws {
		try await CSSearchableIndex(name: CatalogueIndexer.indexName).indexAppEntities(entities(for: identifiers))
	}

	func reindexAllEntities(indexDescription _: CSSearchableIndexDescription) async throws {
		try await CatalogueIndexer.indexAll()
	}
}

// MARK: Beta timeline

/// Every beta, release candidate and release of one update of one platform, such as iOS 27.4.
@available(iOS 27.3, macOS 27.3, *)
struct BetaTimelineEntity: IndexedEntity {
	static let typeDisplayRepresentation: TypeDisplayRepresentation = "Apple Beta"
	static let defaultQuery = BetaTimelineQuery()

	let id: String

	@EntityProperty(title: "Name", description: "The platform and version of the update, such as iOS 27.4 or macOS 26.")
	var name: String

	@EntityProperty(title: "Platform", description: "Which Apple platform it's for: iOS, iPadOS, macOS, watchOS, tvOS, visionOS, HomePod Software or HomeView Software.")
	var platform: String

	@EntityProperty(title: "Latest Build", description: "The newest build Apple has released, such as Beta 2 or Release. Empty when nothing has come out yet.")
	var latestBuild: String?

	@EntityProperty(title: "Expected", description: "True when nothing in it has come out yet, so every build is only expected.")
	var isExpected: Bool

	var displayRepresentation: DisplayRepresentation {
		DisplayRepresentation(title: "\(name)", subtitle: "\(subtitle)", image: .init(systemName: "hammer"))
	}

	private var subtitle: String {
		if let latestBuild { "Beta timeline · Latest: \(latestBuild)" } else { "Beta timeline · Expected" }
	}

	init(_ timeline: BetaTimeline) {
		id = timeline.id
		name = timeline.title
		platform = timeline.platform.rawValue
		latestBuild = timeline.isPredicted ? nil : timeline.latest?.title
		isExpected = timeline.isPredicted
	}

	var attributeSet: CSSearchableItemAttributeSet {
		let attributes = defaultAttributeSet
		attributes.displayName = name
		attributes.title = name
		attributes.contentType = UTType.content.identifier
		attributes.keywords = [name, platform, "\(name) beta", "\(platform) beta", "beta"]
		attributes.contentDescription = subtitle
		return attributes
	}
}

@available(iOS 27.3, macOS 27.3, *)
nonisolated struct BetaTimelineQuery: EntityStringQuery, IndexedEntityQuery {
	func entities(for identifiers: [String]) async throws -> [BetaTimelineEntity] {
		let catalogue = Catalogue.bundled
		return identifiers.compactMap { catalogue.betaTimeline($0).map(BetaTimelineEntity.init) }
	}

	func entities(matching string: String) async throws -> [BetaTimelineEntity] {
		Catalogue.bundled.betaTimelines.filter { matches("\($0.title) beta", string) }.map(BetaTimelineEntity.init)
	}

	func suggestedEntities() async throws -> [BetaTimelineEntity] {
		Catalogue.bundled.betaTimelines.map(BetaTimelineEntity.init)
	}

	func reindexEntities(for identifiers: [String], indexDescription _: CSSearchableIndexDescription) async throws {
		try await CSSearchableIndex(name: CatalogueIndexer.indexName).indexAppEntities(entities(for: identifiers))
	}

	func reindexAllEntities(indexDescription _: CSSearchableIndexDescription) async throws {
		try await CatalogueIndexer.indexAll()
	}
}
