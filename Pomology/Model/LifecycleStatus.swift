import Foundation

/// Where a device is in its life, worked out from the catalogue so every screen, widget and Siri answer agrees.
///
/// Nothing here is stored. It comes from the dates (`announced`, `released`, `discontinued`), the OS support
/// (`latestOS` against the newest released OS), and two sourced, dated properties: `store`, how Apple's Australian
/// store sold the device on the day it was checked, and `serviceStatus`, Apple's own vintage and obsolete lists.
nonisolated enum LifecycleStatus: String, CaseIterable, Codable, Sendable {
	/// Announced, but not on sale yet.
	case comingSoon
	/// Sold new by Apple in Australia.
	case onSale
	/// No longer sold new, but sold in Apple's Certified Refurbished store in Australia.
	case refurbished
	/// No longer sold. It still gets the current major OS, or has no OS, and Apple still services it.
	case supported
	/// Doesn't run the current major version of its OS.
	case noLongerUpdated
	/// On Apple's vintage list: last sold more than 5 and less than 7 years ago.
	case vintage
	/// On Apple's obsolete list: last sold more than 7 years ago. Apple has stopped servicing it.
	case obsolete

	var title: String {
		switch self {
			case .comingSoon: String(localized: "Announced")
			case .onSale: String(localized: "On Sale")
			case .refurbished: String(localized: "Refurbished by Apple")
			case .supported: String(localized: "Supported")
			case .noLongerUpdated: String(localized: "No Longer Updated")
			case .vintage: String(localized: "Vintage")
			case .obsolete: String(localized: "Obsolete")
		}
	}

	var symbol: String {
		switch self {
			case .comingSoon: "clock.badge"
			case .onSale: "bag.fill"
			case .refurbished: "arrow.triangle.2.circlepath"
			case .supported: "checkmark.seal.fill"
			case .noLongerUpdated: "arrow.down.circle"
			case .vintage: "hourglass"
			case .obsolete: "xmark.octagon.fill"
		}
	}

	/// One sentence for a help tip or an accessibility hint.
	var explanation: String {
		switch self {
			case .comingSoon: "Announced, but not on sale yet."
			case .onSale: "Apple sells it new in Australia."
			case .refurbished: "No longer sold new, but Apple sells it in its Certified Refurbished store in Australia."
			case .supported: "No longer sold, but it still gets the current OS or Apple's service."
			case .noLongerUpdated: "It can't run the newest major version of its OS."
			case .vintage: "On Apple's vintage list: Apple stopped selling it more than 5 and less than 7 years ago."
			case .obsolete: "On Apple's obsolete list: Apple stopped selling it more than 7 years ago and no longer services it."
		}
	}

	/// How long a `store` check is trusted for refurbished stock, which comes and goes.
	static let refurbishedTrust: TimeInterval = 90 * 24 * 60 * 60

	/// The status of `device` on `date`. `newestOS` gives the newest OS released by then, for each platform.
	static func of(_ device: Device, newestOS: [OperatingSystem.Platform: OperatingSystem.Version], on date: Date = .now) -> LifecycleStatus {
		let today = isoDay(date)
		func day(_ key: String) -> String? { device.specs[key]?.value.string }

		let released = day("released")
		let discontinued = day("discontinued")
		if let released, released > today { return .comingSoon }
		if released == nil, let announced = day("announced"), announced <= today { return .comingSoon }

		let isSold = discontinued.map { $0 > today } ?? true
		let store = device.specs["store"]?.value.string
		if isSold, store == "New" { return .onSale }
		if store == "Refurbished", wasChecked(device.specs["store"], in: device, within: refurbishedTrust, of: date) { return .refurbished }

		switch device.specs["serviceStatus"]?.value.string {
			case "Obsolete": return .obsolete
			case "Vintage": return .vintage
			default: break
		}

		if let latest = device.specs["latestOS"]?.value.string {
			guard let version = OperatingSystem.Version(latest),
			      let newest = newestOS[version.platform],
			      version.rank >= newest.rank
			else { return .noLongerUpdated }
		}
		return .supported
	}

	/// The newest version of each platform that was out on `date`.
	static func newestOS(in systems: [OperatingSystem], on date: Date = .now) -> [OperatingSystem.Platform: OperatingSystem.Version] {
		let today = isoDay(date)
		var newest: [OperatingSystem.Platform: OperatingSystem.Version] = [:]
		for system in systems {
			guard let released = system.released.value.string, released <= today else { continue }
			if let current = newest[system.platform], current.rank >= system.key.rank { continue }
			newest[system.platform] = system.key
		}
		return newest
	}

	private static func isoDay(_ date: Date) -> String {
		date.formatted(.iso8601.year().month().day().dateSeparator(.dash))
	}

	/// Whether the source behind `spec` was read within `interval` of `date`. Without a date, it can't be trusted.
	private static func wasChecked(_ spec: Spec?, in device: Device, within interval: TimeInterval, of date: Date) -> Bool {
		guard let key = spec?.evidence?.first?.source,
		      let checked = device.sources[key]?.checked,
		      let when = try? Date(checked, strategy: .iso8601.year().month().day().dateSeparator(.dash))
		else { return false }
		return date.timeIntervalSince(when) <= interval
	}
}
