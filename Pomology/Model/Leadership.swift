import Foundation

/// One member of Apple's executive team or Board of Directors, from `Data/Leadership`.
nonisolated struct Leader: Decodable, Hashable, Identifiable, Sendable {
	enum Group: String, Codable, CaseIterable, Hashable, Identifiable, Sendable {
		case executive
		case board

		var id: Self { self }

		var title: String {
			switch self {
				case .executive: "Executive Team"
				case .board: "Board of Directors"
			}
		}
	}

	enum Tier: String, Codable, CaseIterable, Hashable, Sendable {
		case ceo
		case cSuite
		case svp
		case vp
		case fellow
		case chair
		case leadDirector
		case director

		var title: String {
			switch self {
				case .ceo: "Chief Executive Officer"
				case .cSuite: "C-Suite"
				case .svp: "Senior Vice Presidents"
				case .vp: "Vice Presidents"
				case .fellow: "Apple Fellow"
				case .chair: "Executive Chair"
				case .leadDirector: "Lead Independent Director"
				case .director: "Independent Directors"
			}
		}

		var shortLabel: String {
			switch self {
				case .ceo: "CEO"
				case .cSuite: "C-Suite"
				case .svp: "SVP"
				case .vp: "VP"
				case .fellow: "Apple Fellow"
				case .chair: "Chair"
				case .leadDirector: "Lead Director"
				case .director: "Director"
			}
		}
	}

	struct PriorRole: Decodable, Hashable, Sendable {
		let role: String
		let organisation: String
		let period: String?
	}

	let id: String
	let name: String
	let title: String
	let subtitle: String?
	let group: Group
	let alsoOnBoard: Bool?
	let tier: Tier
	let department: String?
	let reportsTo: [String]?
	let joinedApple: Int?
	let joinedBoard: Int?
	let summary: String
	let bio: [String]
	let priorRoles: [PriorRole]?
	let committees: [String]?
	let education: [String]?
	let portrait: String
	let events: [String]?
	let profileURL: URL

	var isOnBoard: Bool { group == .board || alsoOnBoard == true }
	var isExecutive: Bool { group == .executive }
	var managerIDs: [String] { reportsTo ?? [] }
	var eventIDs: [String] { events ?? [] }
}

/// The leadership roster file, from `Data/Leadership/apple-leadership.json`.
nonisolated struct LeadershipRoster: Decodable, Hashable, Identifiable, Sendable {
	let id: String
	let leaders: [Leader]
}
