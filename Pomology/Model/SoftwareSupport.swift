import Foundation

/// What a device shipped with, and how far its software support goes.
///
/// The end is a guess, not a spec, so it's worked out from the catalogue and never stored: from how many major versions
/// earlier models in the device's line got after the one they shipped with (`launchOS` to `latestOS`). Once a device no
/// longer gets the newest major version, the count is exact.
nonisolated struct SoftwareSupport: Hashable, Sendable {
	/// The version it shipped with.
	let launch: OperatingSystem.Version
	/// The major versions after `launch` it got, or probably gets. `nil` when there's no history to estimate them from.
	let updates: Int?
	/// The version `updates` gets to. `nil` alongside `updates`.
	let last: OperatingSystem.Version?
	/// The major versions it probably still has to come, about one a year. 0 once it has ended, and `nil` alongside `updates`.
	let remaining: Int?
	/// Whether it still gets the newest major version, so `updates` and `last` are estimates.
	let isEstimate: Bool
}

extension OperatingSystem.Version {
	/// The platform and number, such as "iOS 18" or "macOS 10.14".
	var label: String { "\(platform.rawValue) \(number)" }
}

extension Catalogue {
	/// How many earlier products the estimate looks at, newest first. Older ones date from when Apple supported devices for less time.
	private static let updateHistoryDepth = 5
	/// The fewest earlier products a line needs before it's judged on its own rather than with the rest of its kind.
	private static let minimumLineHistory = 3

	/// The support for `device` on `date`, or `nil` when it has no OS or its kind has no OS history yet.
	func softwareSupport(for device: Device, on date: Date = .now) -> SoftwareSupport? {
		let newest = LifecycleStatus.newestOS(in: systems, on: date)
		guard let history = updateHistory(of: device, newest: newest) else { return nil }
		if history.hasEnded {
			return SoftwareSupport(launch: history.launch, updates: history.received, last: history.latest, remaining: 0, isEstimate: false)
		}
		guard let typical = typicalUpdates(for: device, newest: newest) else {
			return SoftwareSupport(launch: history.launch, updates: nil, last: nil, remaining: nil, isEstimate: true)
		}
		let total = max(typical, history.received)
		return SoftwareSupport(
			launch: history.launch,
			updates: total,
			last: history.version(afterUpdates: total),
			remaining: total - history.received,
			isEstimate: true
		)
	}

	/// How many major versions after launch devices like `device` usually get, or `nil` when there's no history to judge from.
	private func typicalUpdates(for device: Device, newest: [OperatingSystem.Platform: OperatingSystem.Version]) -> Int? {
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
		let usual = Self.median(judged.map(\.history.received))

		// Devices of the same kind that still get updates have had at least this many, so Apple's current pattern is no shorter.
		let stillSupported = devices
			.filter { $0.category == device.category }
			.compactMap { updateHistory(of: $0, newest: newest) }
			.filter { !$0.hasEnded }
			.map(\.received)
			.max() ?? 0

		return max(usual, stillSupported)
	}

	/// The versions a device has had, from the one it shipped with.
	private struct UpdateHistory {
		let launch: OperatingSystem.Version
		let latest: OperatingSystem.Version
		/// From `launch` on, oldest first. Never empty, and `run[0]` is `launch`.
		let run: [OperatingSystem.Version]
		/// How many major versions it has had after the one it shipped with.
		let received: Int
		/// It no longer gets the newest major version.
		let hasEnded: Bool

		/// The version that's `count` major updates after launch. Past the last one listed, it counts on from there.
		func version(afterUpdates count: Int) -> OperatingSystem.Version {
			if count < run.count { return run[count] }
			let tail = run[run.count - 1]
			return OperatingSystem.Version(platform: tail.platform, major: tail.major + count - (run.count - 1))
		}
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
		return UpdateHistory(
			launch: launch,
			latest: latest,
			run: Array(versions[first...]),
			received: max(0, last - first),
			hasEnded: hasEnded
		)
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
