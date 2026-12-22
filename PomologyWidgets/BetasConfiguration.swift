import AppIntents
import WidgetKit

/// The Betas widget's one setting.
struct BetasConfigurationIntent: WidgetConfigurationIntent {
	static let title: LocalizedStringResource = "Betas"
	static let description = IntentDescription("Choose which update the widget shows.")

	@Parameter(title: "Update")
	var update: BetaUpdateEntity?

	/// The chosen version, such as "27.4", or `nil` for the latest.
	var version: String? {
		update.flatMap { $0.id == BetaUpdateEntity.latest.id ? nil : $0.id }
	}
}

/// An update the widget can show, such as 27.4, on every platform that has it.
nonisolated struct BetaUpdateEntity: AppEntity {
	static let typeDisplayRepresentation: TypeDisplayRepresentation = "Update"
	static let defaultQuery = BetaUpdateQuery()

	/// Each platform's newest update in progress.
	static let latest = BetaUpdateEntity(id: "latest", name: "", platforms: [])

	/// Such as "27.4", or "latest".
	let id: String
	/// Such as "27.4", or "28" for a major version's first release.
	let name: String
	let platforms: [BetaTimeline.Platform]

	var displayRepresentation: DisplayRepresentation {
		if id == Self.latest.id {
			return DisplayRepresentation(title: "Latest", subtitle: "The newest update in progress")
		}
		guard !platforms.isEmpty else { return DisplayRepresentation(title: "\(name)") }
		return DisplayRepresentation(title: "\(name)", subtitle: "\(platforms.map(\.rawValue).joined(separator: ", "))")
	}
}

nonisolated struct BetaUpdateQuery: EntityQuery {
	/// A saved version that's gone from the data is kept, so it comes back if the data does.
	/// Until then the widget shows the latest.
	func entities(for identifiers: [String]) async throws -> [BetaUpdateEntity] {
		let all = Self.all()
		return identifiers.map { id in
			all.first { $0.id == id } ?? BetaUpdateEntity(id: id, name: id, platforms: [])
		}
	}

	func suggestedEntities() async throws -> [BetaUpdateEntity] {
		Self.all()
	}

	func defaultResult() async -> BetaUpdateEntity? {
		.latest
	}

	/// Latest, then every version in the data, newest first.
	private static func all() -> [BetaUpdateEntity] {
		[.latest] + BetaSchedule.versions(in: WidgetData.betaTimelines()).map {
			BetaUpdateEntity(id: $0.id, name: $0.name, platforms: $0.platforms)
		}
	}
}
