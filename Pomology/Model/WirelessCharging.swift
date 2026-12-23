import Foundation

/// How an iPhone charges wirelessly, and the fastest rate Apple quotes for it.
nonisolated struct WirelessCharging: Hashable, Sendable {
	enum Standard: String, Hashable, Sendable {
		case none, qi, magsafe
		case qi2MagSafe = "qi2-magsafe"

		var title: String {
			switch self {
				case .none: String(localized: "None")
				case .qi: String(localized: "Qi")
				// MagSafe says enough by itself, whichever Qi it's built on.
				case .magsafe, .qi2MagSafe: String(localized: "MagSafe")
			}
		}

		var hasMagSafe: Bool { self == .magsafe || self == .qi2MagSafe }
	}

	let standard: Standard
	/// Watts. Nil only when there's no wireless charging at all.
	let speed: Double?

	/// Reads `{"case": "qi", "speed": 7.5}` or `{"case": "none"}`.
	init?(_ value: JSONValue) {
		guard case let .object(fields) = value, let raw = fields["case"]?.string, let standard = Standard(rawValue: raw) else { return nil }
		self.standard = standard
		speed = fields["speed"]?.number
		if standard != .none, speed == nil { return nil }
	}
}
