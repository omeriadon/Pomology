import AppIntents
import Foundation

/// One kind of spec, such as weight or refresh rate. They come from `properties.json`, so a new property can be asked about without code.
struct SpecEntity: AppEntity {
	static let typeDisplayRepresentation: TypeDisplayRepresentation = "Spec"
	static let defaultQuery = SpecQuery()

	/// The property's key in `properties.json`.
	let id: String

	@EntityProperty(title: "Name", description: "The spec's name as the app shows it, such as Weight, Max Refresh Rate, Battery Life or Launch Price.")
	var name: String

	@EntityProperty(title: "Section", description: "The group the spec belongs to on a device's page, such as Display, Performance or Battery.")
	var section: String

	@EntityProperty(title: "Unit", description: "The unit its numbers are in, such as mm, g, Hz, GB or hours. Empty when it has none.")
	var unit: String?

	@EntityProperty(title: "Explanation", description: "What the spec means and how it's measured. Empty when there's nothing to add.")
	var explanation: String?

	var displayRepresentation: DisplayRepresentation {
		DisplayRepresentation(title: "\(name)", subtitle: "\(section)")
	}

	init(_ property: Property, in catalogue: Catalogue) {
		id = property.key
		name = property.label
		section = catalogue.sections.first { $0.id == property.section }?.title ?? property.section
		unit = property.unit
		explanation = property.help
	}

	/// Specs a device has: the ones scoped to a device, its screens, cameras, chip, configurations, cases or charging cases.
	static func isAskable(_ property: Property, in catalogue: Catalogue) -> Bool {
		switch property.scope {
			case .device, .screen, .camera, .chip, .configuration, .watchCase, .chargingCase:
				catalogue.isInUse(property)
			default:
				false
		}
	}

	static func all(in catalogue: Catalogue) -> [SpecEntity] {
		catalogue.properties.filter { isAskable($0, in: catalogue) }.map { SpecEntity($0, in: catalogue) }
	}
}

nonisolated enum SpecLookup {
	/// The property a person means by a name such as "refresh rate", "weight" or "refreshRate".
	static func property(named name: String, in catalogue: Catalogue) -> Property? {
		let wanted = normalise(name)
		guard !wanted.isEmpty else { return nil }
		let askable = catalogue.properties.filter { SpecEntity.isAskable($0, in: catalogue) }
		return askable.first { normalise($0.key) == wanted }
			?? askable.first { normalise($0.label) == wanted }
			?? askable.first { normalise($0.label).contains(wanted) }
			?? askable.first { wanted.contains(normalise($0.label)) }
	}

	private static func normalise(_ text: String) -> String {
		text.lowercased().filter { $0.isLetter || $0.isNumber }
	}
}

nonisolated struct SpecQuery: EnumerableEntityQuery, EntityStringQuery {
	func allEntities() async throws -> [SpecEntity] {
		SpecEntity.all(in: .bundled)
	}

	func entities(for identifiers: [String]) async throws -> [SpecEntity] {
		let catalogue = Catalogue.bundled
		return SpecEntity.all(in: catalogue).filter { identifiers.contains($0.id) }
	}

	func entities(matching string: String) async throws -> [SpecEntity] {
		let catalogue = Catalogue.bundled
		let tokens = string.split(whereSeparator: \.isWhitespace)
		return SpecEntity.all(in: catalogue).filter { spec in
			tokens.allSatisfy { spec.name.localizedStandardContains($0) || spec.id.localizedStandardContains($0) }
		}
	}
}
