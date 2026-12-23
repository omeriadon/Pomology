import AppIntents
import CoreSpotlight
import Foundation
import UniformTypeIdentifiers

/// One glossary term, such as ProMotion or Dynamic Island, so Spotlight and Siri can find its page.
@available(iOS 27.3, macOS 27.3, *)
struct GlossaryTermEntity: IndexedEntity {
	static let typeDisplayRepresentation: TypeDisplayRepresentation = "Glossary Term"
	static let defaultQuery = GlossaryTermQuery()

	let id: String

	@EntityProperty(title: "Term", description: "The glossary term, such as ProMotion or Dynamic Island.")
	var name: String

	@EntityProperty(title: "Definition", description: "What the term means.")
	var definition: String

	var displayRepresentation: DisplayRepresentation {
		DisplayRepresentation(title: "\(name)", subtitle: "Glossary", image: .init(systemName: "character.book.closed"))
	}

	init(_ term: GlossaryTerm) {
		id = term.id
		name = term.term
		definition = term.definition
	}

	static func all(in catalogue: Catalogue) -> [GlossaryTermEntity] {
		catalogue.glossary.flatMap(\.terms).map(GlossaryTermEntity.init)
	}

	var attributeSet: CSSearchableItemAttributeSet {
		let attributes = defaultAttributeSet
		attributes.displayName = name
		attributes.title = name
		attributes.contentType = UTType.content.identifier
		attributes.keywords = [name, "glossary", "term"]
		attributes.contentDescription = definition
		return attributes
	}
}

@available(iOS 27.3, macOS 27.3, *)
nonisolated struct GlossaryTermQuery: EntityStringQuery, IndexedEntityQuery {
	func entities(for identifiers: [String]) async throws -> [GlossaryTermEntity] {
		let catalogue = Catalogue.bundled
		return identifiers.compactMap { catalogue.glossaryTerm($0).map(GlossaryTermEntity.init) }
	}

	func entities(matching string: String) async throws -> [GlossaryTermEntity] {
		GlossaryTermEntity.all(in: .bundled).filter { matches("\($0.name) \($0.definition)", string) }
	}

	func suggestedEntities() async throws -> [GlossaryTermEntity] {
		GlossaryTermEntity.all(in: .bundled)
	}

	func reindexEntities(for identifiers: [String], indexDescription _: CSSearchableIndexDescription) async throws {
		try await CSSearchableIndex(name: CatalogueIndexer.indexName).indexAppEntities(entities(for: identifiers))
	}

	func reindexAllEntities(indexDescription _: CSSearchableIndexDescription) async throws {
		try await CatalogueIndexer.indexAll()
	}
}

@available(iOS 27.3, macOS 27.3, *)
struct OpenGlossaryTermIntent: OpenIntent {
	static let title: LocalizedStringResource = "Open Glossary Term"
	static let description = IntentDescription("Opens a glossary term's page in Pomology.")

	@Parameter(title: "Term", description: "The glossary term to open.")
	var target: GlossaryTermEntity

	@MainActor
	func perform() async throws -> some IntentResult {
		AppBridge.open(.glossaryTerm(target.id))
		return .result()
	}
}
