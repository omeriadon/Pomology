import Foundation

/// One of the Environments built into visionOS: a landscape to sit in, or a light that tints the room.
nonisolated struct VisionEnvironment: Decodable, Hashable, Identifiable, Sendable {
	enum Kind: String, Decodable, Hashable, CaseIterable, Identifiable, Sendable {
		case landscape, light

		var id: Self { self }

		var title: String {
			switch self {
				case .landscape: String(localized: "Landscapes")
				case .light: String(localized: "Light")
			}
		}
	}

	struct Credit: Decodable, Hashable, Sendable {
		let name: String
		let url: URL
	}

	let id: String
	let name: String
	let kind: Kind
	/// Where it is, such as Oregon. A light has no place.
	let place: String?
	let summary: String
	/// The ID of the visionOS version it arrived with.
	let system: String
	/// Every landscape picture is this wide for its height.
	static let pictureShape = 1.6

	/// The asset name of its picture.
	let preview: String
	/// Who recorded the video the picture comes from, when it isn't Apple's own.
	let credit: Credit?
}

/// The file in `Data/Environments`.
nonisolated struct EnvironmentCollection: Decodable, Hashable, Identifiable, Sendable {
	let id: String
	let environments: [VisionEnvironment]
}
