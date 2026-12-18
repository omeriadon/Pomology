import Foundation

/// How many more major OS versions a device will likely get.
///
/// It's a guess, not a spec, so it's worked out from the catalogue and never stored: from how many major versions
/// earlier models in the device's line got after the one they shipped with (`launchOS` to `latestOS`).
nonisolated enum UpdatesLeft: Hashable, Sendable {
	/// It no longer gets the newest major version of its OS.
	case ended(platform: OperatingSystem.Platform)
	/// It still gets the newest major version.
	case estimate(Estimate)

	nonisolated struct Estimate: Hashable, Sendable {
		/// The major versions still to come if Apple keeps to the pattern. Zero when it has already had as many as usual.
		let remaining: Int
		/// How many major versions after the one they shipped with the devices it's judged from usually got.
		let typical: Int
		/// How many major versions it has had after the one it shipped with.
		let received: Int
		let platform: OperatingSystem.Platform
		/// Who it's judged from, such as "iPhones" or "MacBook Air models".
		let basis: String
	}
}

extension Catalogue {
	/// How many earlier products the estimate looks at, newest first. Older ones date from when Apple supported devices for less time.
	private static let updateHistoryDepth = 5
	/// The fewest earlier products a line needs before it's judged on its own rather than with the rest of its kind.
	private static let minimumLineHistory = 3

	/// The estimate for `device` on `date`, or `nil` when it has no OS or its kind has no history to judge from yet.
	func updatesLeft(for device: Device, on date: Date = .now) -> UpdatesLeft? {
		let newest = LifecycleStatus.newestOS(in: systems, on: date)
		guard let history = updateHistory(of: device, newest: newest) else { return nil }
		if history.hasEnded {
			return .ended(platform: history.platform)
		}

		let released = device.released ?? "9999"
		let earlier = devices.compactMap { other -> (device: Device, history: UpdateHistory)? in
			guard other.category == device.category,
			      (other.released ?? "9999") < released,
			      let history = updateHistory(of: other, newest: newest),
			      history.hasEnded
			else { return nil }
			return (other, history)
		}

		let inLine = Self.newestProducts(earlier.filter { $0.device.line == device.line })
		let judgedByLine = inLine.count >= Self.minimumLineHistory
		let judged = judgedByLine ? inLine : Self.newestProducts(earlier)
		guard judged.count >= Self.minimumLineHistory else { return nil }
		let usual = Self.median(judged.map { $0.history.received })

		// Devices of the same kind that still get updates have had at least this many, so Apple's current pattern is no shorter.
		let stillSupported = devices
			.filter { $0.category == device.category }
			.compactMap { updateHistory(of: $0, newest: newest) }
			.filter { !$0.hasEnded }
			.map(\.received)
			.max() ?? 0

		let category = device.deviceCategory
		let kind = category?.pluralTitle ?? device.category
		let basis: String = if judgedByLine, usual >= stillSupported, let category {
			"\(category.familyTitle(device.line)) models"
		} else {
			kind
		}

		let typical = max(usual, stillSupported)
		return .estimate(UpdatesLeft.Estimate(
			remaining: max(0, typical - history.received),
			typical: typical,
			received: history.received,
			platform: history.platform,
			basis: basis
		))
	}

	/// The major versions a device has had after the one it shipped with.
	private nonisolated struct UpdateHistory {
		let received: Int
		/// It no longer gets the newest major version.
		let hasEnded: Bool
		/// The platform it runs now, so an iPad that shipped with iOS 12 gives iPadOS.
		let platform: OperatingSystem.Platform
	}

	private func updateHistory(of device: Device, newest: [OperatingSystem.Platform: OperatingSystem.Version]) -> UpdateHistory? {
		func version(_ key: String) -> OperatingSystem.Version? {
			device.specs[key]?.value.string.flatMap(OperatingSystem.Version.init)
		}
		guard let launch = version("launchOS"),
		      let latest = version("latestOS"),
		      let current = newest[latest.platform]
		else { return nil }

		// iPads ran iOS until iPadOS 13 took over its numbering, so their versions run on from one to the other.
		let crossesToiPadOS = launch.platform == .iOS && latest.platform == .iPadOS
		let versions = systems
			.map(\.key)
			.filter { key in
				if crossesToiPadOS {
					return (key.platform == .iOS && key.major < 13) || key.platform == .iPadOS
				}
				return key.platform == launch.platform
			}
			.sorted { $0.rank < $1.rank }

		let hasEnded = latest.rank < current.rank
		guard let first = versions.firstIndex(of: launch),
		      let last = versions.firstIndex(of: hasEnded ? latest : current)
		else { return nil }
		return UpdateHistory(received: max(0, last - first), hasEnded: hasEnded, platform: latest.platform)
	}

	/// One device for each product, so sizes of one model don't count twice, keeping the newest products.
	private static func newestProducts(_ entries: [(device: Device, history: UpdateHistory)]) -> [(device: Device, history: UpdateHistory)] {
		var seen: Set<String> = []
		let products = entries
			.sorted { ($0.device.released ?? "", $0.device.name) > ($1.device.released ?? "", $1.device.name) }
			.filter { entry in
				seen.insert(entry.device.variantGroup?.id ?? entry.device.id).inserted
			}
		return Array(products.prefix(updateHistoryDepth))
	}

	private static func median(_ values: [Int]) -> Int {
		let sorted = values.sorted()
		let middle = sorted.count / 2
		if sorted.count.isMultiple(of: 2) {
			return Int((Double(sorted[middle - 1] + sorted[middle]) / 2).rounded())
		}
		return sorted[middle]
	}
}

extension DeviceCategory {
	/// The kind of device in a sentence, such as "iPhones" or "Apple Watches".
	var pluralTitle: String {
		switch self {
			case .iphone: "iPhones"
			case .ipad: "iPads"
			case .mac: "Macs"
			case .watch: "Apple Watches"
			case .vision: "Vision Pro models"
			case .airpods: "AirPods"
			case .homepod: "HomePods"
			case .appletv: "Apple TVs"
			case .homeview: "HomeViews"
		}
	}
}
