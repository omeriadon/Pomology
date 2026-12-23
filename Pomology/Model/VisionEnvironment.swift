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

	/// What it looks like by day or by night: a panorama to look around, or a still picture.
	struct Scene: Decodable, Hashable, Sendable {
		let asset: String
		/// How far above and below the horizon a panorama reaches, in degrees. A still has neither.
		let up: Double?
		let down: Double?
		/// Who recorded it, when it isn't Apple's own picture.
		let credit: Credit?

		var band: PanoramaBand? {
			guard let up, let down else { return nil }
			return PanoramaBand(up: up, down: down)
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
	/// The picture in the grid.
	let preview: String
	let day: Scene?
	let night: Scene?

	/// Whether there's a panorama to look around.
	var isExplorable: Bool { day?.band != nil || night?.band != nil }
}

/// The part of the sphere a panorama covers: all the way around, but only so far up and down.
nonisolated struct PanoramaBand: Hashable, Sendable {
	let up: Double
	let down: Double

	var height: Double { up + down }
}

/// The file in `Data/Environments`.
nonisolated struct EnvironmentCollection: Decodable, Hashable, Identifiable, Sendable {
	let id: String
	let environments: [VisionEnvironment]
}
