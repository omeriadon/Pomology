import Foundation

/// Whose prices and dates the catalogue shows. The catalogue's own values are Australian, and `us` holds what differs.
nonisolated enum Region: String, CaseIterable, Identifiable, Sendable {
	case australia
	case unitedStates

	static let key = "region"

	var id: Self { self }

	var title: String {
		switch self {
			case .australia: String(localized: "Australia")
			case .unitedStates: String(localized: "United States")
		}
	}

	var currencyCode: String {
		switch self {
			case .australia: "AUD"
			case .unitedStates: "USD"
		}
	}

	/// Written in front of a price, such as the A$ in A$1,999.
	var currencyPrefix: String {
		switch self {
			case .australia: "A$"
			case .unitedStates: "US$"
		}
	}

	/// The one picked in Settings, or else the one that suits the device.
	static var current: Region {
		UserDefaults.standard.string(forKey: key).flatMap(Region.init) ?? device
	}

	static var device: Region {
		Locale.current.region == .unitedStates ? .unitedStates : .australia
	}
}

nonisolated extension JSONValue {
	/// The amount of a price in the current region's currency. Nil when this isn't a price, or the price isn't known.
	var price: Double? {
		if case let .object(prices) = self { prices[Region.current.currencyCode]?.number } else { nil }
	}
}
