import Foundation

/// A status a device has had, and the day it began. `since` is `nil` when the catalogue doesn't say.
nonisolated struct StatusChange: Identifiable, Hashable, Sendable {
	let status: LifecycleStatus
	let since: Date?

	var id: LifecycleStatus { status }
}

extension Catalogue {
	/// Where `device` is in its life on `date`. It reads the same on every screen, widget and Siri answer.
	func status(of device: Device, on date: Date = .now) -> LifecycleStatus {
		LifecycleStatus.of(device, newestOS: LifecycleStatus.newestOS(in: systems, on: date), on: date)
	}

	/// Every status `device` has had by `date`, oldest first, with the day each began. Statuses can overlap, so a device
	/// can be Supported and then Vintage, and both stay listed. Vintage and Obsolete start 5 and 7 years after Apple stopped
	/// selling it, so those two are listed as soon as that day is known, even when it's still ahead.
	func statusHistory(of device: Device, on date: Date = .now) -> [StatusChange] {
		func day(_ text: String?) -> Date? {
			text.flatMap { try? Date($0, strategy: .iso8601.year().month().day()) }
		}
		func yearsAfter(_ start: Date?, _ years: Int) -> Date? {
			guard let start else { return nil }
			var calendar = Calendar(identifier: .gregorian)
			calendar.timeZone = .gmt
			return calendar.date(byAdding: .year, value: years, to: start)
		}

		let announced = day(device.specs["announced"]?.value.string)
		let released = day(device.specs["released"]?.value.string)
		let discontinued = day(device.specs["discontinued"]?.value.string)
		let store = device.specs["store"]?.value.string
		let serviceStatus = device.specs["serviceStatus"]?.value.string
		let latest = device.specs["latestOS"]?.value.string.flatMap(OperatingSystem.Version.init)

		var history: [StatusChange] = []
		func add(_ status: LifecycleStatus, _ since: Date?) {
			history.append(StatusChange(status: status, since: since))
		}

		if let announced { add(.comingSoon, announced) }

		if let released, released <= date {
			// Apple sells it new from release until it stops, or until now while the store still lists it.
			if discontinued != nil || store == "New" { add(.onSale, released) }
			if status(of: device, on: date) == .refurbished { add(.refurbished, discontinued) }

			// Once Apple stops selling it, it's supported until a newer major OS leaves it behind, then it's no longer updated.
			let hasEnded = discontinued.map { $0 <= date } ?? (store != "New")
			if hasEnded {
				let outdated: Date? = latest.flatMap { latest in
					systems
						.filter { $0.platform == latest.platform && $0.key.rank > latest.rank }
						.compactMap { day($0.released.value.string) }
						.filter { $0 <= date }
						.min()
				}
				if let discontinued, outdated.map({ $0 > discontinued }) ?? true {
					add(.supported, discontinued)
				} else if discontinued == nil, outdated == nil {
					add(.supported, nil)
				}
				if let outdated { add(.noLongerUpdated, outdated) }
			}
		}

		let vintage = yearsAfter(discontinued, 5)
		if vintage != nil || serviceStatus == "Vintage" || serviceStatus == "Obsolete" { add(.vintage, vintage) }
		let obsolete = yearsAfter(discontinued, 7)
		if obsolete != nil || serviceStatus == "Obsolete" { add(.obsolete, obsolete) }

		// Dates stay in the order they were added when they're the same, and unknown dates go last.
		return history
			.enumerated()
			.filter { [.vintage, .obsolete].contains($0.element.status) || $0.element.since.map { $0 <= date } ?? true }
			.sorted { ($0.element.since ?? .distantFuture, $0.offset) < ($1.element.since ?? .distantFuture, $1.offset) }
			.map(\.element)
	}
}
