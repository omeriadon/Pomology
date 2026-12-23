import AppIntents
import CoreSpotlight
import Foundation
import UniformTypeIdentifiers

/// The kinds of Apple device in the catalogue.
@available(iOS 27.3, macOS 27.3, *)
nonisolated enum DeviceKind: String, AppEnum, CaseIterable {
	case iphone, ipad, mac, watch, vision, airpods, ipod, homepod, appletv, homeview

	static let typeDisplayRepresentation: TypeDisplayRepresentation = "Kind of Device"
	static let caseDisplayRepresentations: [DeviceKind: DisplayRepresentation] = [
		.iphone: "iPhone",
		.ipad: "iPad",
		.mac: "Mac",
		.watch: "Apple Watch",
		.vision: "Apple Vision Pro",
		.airpods: "AirPods",
		.ipod: "iPod",
		.homepod: "HomePod",
		.appletv: "Apple TV",
		.homeview: "HomeView",
	]

	var title: String { DeviceCategory(rawValue: rawValue)?.title ?? rawValue }
}

/// One Apple device in the catalogue, such as the iPhone 16 Pro or the MacBook Air with M5.
@available(iOS 27.3, macOS 27.3, *)
struct DeviceEntity: IndexedEntity {
	static let typeDisplayRepresentation: TypeDisplayRepresentation = "Apple Device"
	static let defaultQuery = DeviceQuery()

	let id: String

	@EntityProperty(title: "Name", description: "The device's full name as Apple sells it, such as iPhone 16 Pro or MacBook Air 13-inch (M5).")
	var name: String

	@EntityProperty(title: "Kind", description: "The kind of device: iPhone, iPad, Mac, Apple Watch, Apple Vision Pro, AirPods, iPod, HomePod, Apple TV or HomeView.")
	var kind: DeviceKind?

	@EntityProperty(title: "Product Line", description: "The product family it belongs to, such as iPhone Pro, iPad Air or MacBook Pro.")
	var family: String

	@EntityProperty(title: "Release Date", description: "The day it went on sale in Australia. Empty when the catalogue doesn't know.")
	var releaseDate: Date?

	@EntityProperty(title: "Launch Price", description: "The starting price when it launched, in the currency of the region picked in Settings, for the smallest storage size. Empty when the catalogue doesn't know.")
	var launchPrice: Double?

	@EntityProperty(title: "Chip", description: "The name of its main chip, such as A18 Pro or M5. Empty when it has none or the catalogue doesn't know.")
	var chipName: String?

	@EntityProperty(title: "Model Numbers", description: "Apple's model numbers for it, each starting with the letter A followed by four digits, such as A2848.")
	var modelNumbers: [String]

	@EntityProperty(title: "Model Identifier", description: "The identifier software reports, such as iPhone15,2 or Mac16,1. Empty when the catalogue doesn't have one.")
	var modelIdentifier: String?

	private let symbol: String
	private let photo: String?
	private let subtitle: String

	var displayRepresentation: DisplayRepresentation {
		DisplayRepresentation(title: "\(name)", subtitle: "\(subtitle)", image: SpotlightThumbnail.image(for: photo, symbol: symbol))
	}

	init(_ device: Device) {
		let catalogue = Catalogue.bundled
		// The plain properties come first, because setting an entity property uses the whole entity.
		id = device.id
		symbol = device.artSymbol
		photo = device.imageAsset
		// The name already says what kind of device it is, so the subtitle tells apart models that share a name.
		let chip = device.chipID.flatMap { catalogue.parts[$0]?.name }
		subtitle = [chip, device.year.map(String.init)].compactMap(\.self).joined(separator: " · ")
		name = device.name
		kind = DeviceKind(rawValue: device.category)
		family = device.deviceCategory?.familyTitle(device.line) ?? device.line
		releaseDate = CatalogueDates.date(device.released)
		launchPrice = DeviceEntity.price(of: device)
		chipName = chip
		modelNumbers = device.specs["modelNumbers"]?.value.strings ?? []
		modelIdentifier = device.specs["modelIdentifier"]?.value.string
	}

	/// The launch price in the current region's currency, or nil when it isn't known.
	static func price(of device: Device) -> Double? {
		device.specs["launchPrice"]?.value.price
	}

	var attributeSet: CSSearchableItemAttributeSet {
		let attributes = defaultAttributeSet
		attributes.displayName = name
		attributes.title = name
		attributes.contentType = UTType.content.identifier
		attributes.keywords = [name, family, chipName].compactMap(\.self) + modelNumbers + [modelIdentifier].compactMap(\.self)
		attributes.contentDescription = subtitle
		attributes.thumbnailData = SpotlightThumbnail.data(for: photo)
		return attributes
	}
}

@available(iOS 27.3, macOS 27.3, *)
nonisolated struct DeviceQuery: EntityStringQuery, IndexedEntityQuery {
	func entities(for identifiers: [String]) async throws -> [DeviceEntity] {
		let catalogue = Catalogue.bundled
		return identifiers.compactMap { catalogue.device($0).map(DeviceEntity.init) }
	}

	/// Matches a model number or identifier exactly, and otherwise searches names the way the app's search box does.
	func entities(matching string: String) async throws -> [DeviceEntity] {
		let catalogue = Catalogue.bundled
		let exact = DeviceIdentifier.matches(string, in: catalogue)
		if !exact.isEmpty { return exact.map(DeviceEntity.init) }
		guard let scores = DeviceSearch.scores(for: catalogue.devices, query: string, in: catalogue) else { return [] }
		return catalogue.devices
			.filter { scores[$0.id] != nil }
			.sorted { (scores[$0.id] ?? 0) > (scores[$1.id] ?? 0) }
			.prefix(25)
			.map(DeviceEntity.init)
	}

	func suggestedEntities() async throws -> [DeviceEntity] {
		Catalogue.bundled.devices.map(DeviceEntity.init)
	}

	func reindexEntities(for identifiers: [String], indexDescription _: CSSearchableIndexDescription) async throws {
		let entities = try await entities(for: identifiers)
		try await CSSearchableIndex(name: CatalogueIndexer.indexName).indexAppEntities(entities)
	}

	func reindexAllEntities(indexDescription _: CSSearchableIndexDescription) async throws {
		try await CatalogueIndexer.indexAll()
	}
}
