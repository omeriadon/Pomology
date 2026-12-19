import Foundation

/// One device's value for a spec, placed by its release date, for the Spec History chart.
nonisolated struct HistoryPoint: Identifiable, Hashable, Sendable {
	let id: String
	let name: String
	/// The product line's id, such as `pro-max`.
	let line: String
	/// The product line's name, such as "iPhone Pro Max".
	let family: String
	let released: Date
	let value: Double
}

/// Chooses which specs can be charted and places each device's value by its release date.
nonisolated enum SpecHistory {
	/// Device specs that are numbers or prices and have a direction (higher or lower is better), so a chart reads the right way.
	static func metrics(in properties: [Property], for category: DeviceCategory) -> [Property] {
		properties.filter { property in
			property.scope == .device
				&& property.better != nil
				&& (property.type == .number || property.type == .money)
				&& property.applies(to: category.rawValue)
		}
	}

	/// The number a device has for this spec, or `nil` when it's unknown. Prices use Australian dollars.
	static func value(of property: Property, on device: Device) -> Double? {
		guard let value = device.specs[property.key]?.value else { return nil }
		if property.type == .money {
			guard case let .object(prices) = value else { return nil }
			return prices["AUD"]?.number
		}
		return value.number
	}

	/// The release date as a day, or 1 January of the release year when only the year is known.
	static func releaseDate(of device: Device) -> Date? {
		var calendar = Calendar(identifier: .gregorian)
		calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
		let parts = (device.released ?? "").split(separator: "-").compactMap { Int($0) }
		guard let year = parts.first ?? device.year else { return nil }
		let components = DateComponents(
			calendar: calendar,
			timeZone: calendar.timeZone,
			year: year,
			month: parts.count >= 2 ? parts[1] : 1,
			day: parts.count >= 3 ? parts[2] : 1
		)
		return calendar.date(from: components)
	}

	/// Every device in the category with a release date and a value for the spec, oldest first. Devices with an unknown value aren't returned.
	static func points(for property: Property, in devices: [Device]) -> [HistoryPoint] {
		devices.compactMap { device -> HistoryPoint? in
			guard let released = releaseDate(of: device), let value = value(of: property, on: device) else { return nil }
			return HistoryPoint(
				id: device.id,
				name: device.name,
				line: device.line,
				family: device.deviceCategory?.familyTitle(device.line) ?? device.line,
				released: released,
				value: value
			)
		}
		.sorted { ($0.released, $0.name) < ($1.released, $1.name) }
	}
}
