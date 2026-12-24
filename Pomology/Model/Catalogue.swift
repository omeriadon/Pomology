import Foundation
import OSLog

/// A spec ready to show, compare or sort.
nonisolated struct SpecRow: Identifiable, Hashable, Sendable {
	/// Matches across devices, so the same row can be lined up in Compare.
	let id: String
	let label: String
	/// The screen this row belongs to, when the device has more than one.
	let group: String?
	let property: Property
	let spec: Spec?
	let source: Source?
	/// Optional pre-formatted marketing text (e.g. "18MP Center Stage", "48MP Fusion Telephoto") while keeping numeric `spec` intact.
	var displayText: String?

	var value: JSONValue { spec?.value ?? .null }
	var isKnown: Bool { value != .null }

	/// Every number this row has: one, several, or each memory size when that depends on storage.
	var numbers: [Double] {
		if property.type == .number, let groups = spec?.byStorage {
			return Array(Set(groups.flatMap(\.memory))).sorted()
		}
		return value.number.map { [$0] } ?? value.numbers
	}

	/// What makes two known values the same. Unlike `value`, it counts the chip version and every memory size.
	var identity: [String] {
		[value.description, spec?.variant ?? "", spec?.byStorage == nil ? "" : numbers.description]
	}
}

/// Everything in the catalogue. A value never changes; an update from GitHub swaps in a new one.
/// It's a class so that handing it to a view copies one reference, not every list in it, and SwiftUI can tell at once that it's the same.
final nonisolated class Catalogue: Sendable {
	let sections: [PropertySection]
	let properties: [Property]
	let devices: [Device]
	/// The device this Mac or iPhone is, if the catalogue has it.
	let currentDevice: Device?
	let parts: [String: Part]
	/// Newest year first, then by platform.
	let systems: [OperatingSystem]
	/// Newest first.
	let events: [PastEvent]
	/// Confirmed upcoming or live events, soonest first.
	let confirmedEvents: [ConfirmedEvent]
	/// Predictions, latest first.
	let upcomingEvents: [UpcomingEvent]
	/// By platform, then newest version first.
	let betaTimelines: [BetaTimeline]
	/// The glossary, A to Z with numbers first.
	let glossary: [GlossaryPage]
	/// The order the glossary terms come up as the word of the day, if the list has been published.
	let wordOfTheDay: WordOfTheDay?
	/// Deduplicated stock wallpapers, grouped by platform/device family.
	let wallpaperCollections: [WallpaperCollection]
	/// All unique wallpapers across every collection.
	let wallpapers: [Wallpaper]
	/// The Environments built into visionOS, newest landscapes first.
	let environments: [VisionEnvironment]
	/// Apple's executive team and Board of Directors, in display order.
	let leaders: [Leader]
	/// Apple's subscriptions, by category and then their order in it.
	let services: [Service]
	/// Geekbench 6 scores by chip, and the highest score for each bar's scale.
	let performance: ChipPerformance
	private let systemsByID: [String: OperatingSystem]
	private let devicesByID: [String: Device]
	private let rowsByDevice: [String: [SpecRow]]
	private let rowLookup: [String: [String: SpecRow]]
	private let deviceIDsByPart: [String: [String]]
	/// Worked out once, because lists ask for these every time they're drawn.
	private let devicesByCategory: [String: [Device]]
	private let partsByKind: [Part.Kind: [Part]]
	/// The first and last OS each device runs.
	private let supportByDevice: [String: Support]
	private let devicesBySystem: [String: [Device]]
	/// The kinds of device in the catalogue, such as `iphone`.
	private let categories: Set<String>
	/// Devices grouped by `variantGroup.id`, in display order.
	private let variantsByGroup: [String: [Device]]
	private let wallpapersByID: [String: Wallpaper]
	private let wallpapersByDevice: [String: [Wallpaper]]
	private let wallpapersBySystem: [String: [Wallpaper]]
	private let wallpapersByGroup: [Wallpaper.Group: [Wallpaper]]
	private let leadersByID: [String: Leader]
	private let eventByDevice: [String: PastEvent]
	/// What Apple charges to fix each device or accessory, by its ID.
	private let repairsByID: [String: RepairCosts]

	/// The catalogue the app shows now: the newest data it has downloaded, or the copy it shipped with.
	/// It's still called `bundled` from before downloads, so the many places that read it didn't have to change.
	static var bundled: Catalogue { current }

	/// The catalogue the app shows now. It changes when an update from GitHub is applied.
	static var current: Catalogue { LiveCatalogue.shared.catalogue }

	convenience init(files: [URL]) {
		self.init(contents: CatalogueContents(files: files))
	}

	init(contents: CatalogueContents) {
		for problem in contents.unreadable {
			Logger(subsystem: "Pomology", category: "Catalogue").fault("Couldn't read \(problem.file.lastPathComponent): \(problem.error)")
			assertionFailure("Couldn't read \(problem.file.lastPathComponent): \(problem.error)")
		}

		sections = contents.list.sections
		properties = contents.list.properties
		parts = contents.parts
		let order = OperatingSystem.Platform.allCases
		systems = contents.systems.sorted {
			($1.year ?? 0, order.firstIndex(of: $0.platform)!) < ($0.year ?? 0, order.firstIndex(of: $1.platform)!)
		}
		systemsByID = Dictionary(uniqueKeysWithValues: contents.systems.map { ($0.id, $0) })
		events = contents.events.sorted { ($0.day, $0.id) > ($1.day, $1.id) }
		var byDeviceEvent: [String: PastEvent] = [:]
		for event in events.reversed() {
			for id in event.devices where byDeviceEvent[id] == nil {
				byDeviceEvent[id] = event
			}
		}
		eventByDevice = byDeviceEvent
		confirmedEvents = contents.confirmedEvents.sorted { ($0.startsAt, $0.id) < ($1.startsAt, $1.id) }
		upcomingEvents = contents.upcomingEvents.sorted {
			($0.expected?.last.index ?? 0, $0.id) > ($1.expected?.last.index ?? 0, $1.id)
		}
		let platforms = BetaTimeline.Platform.allCases
		betaTimelines = contents.betaTimelines.sorted {
			(platforms.firstIndex(of: $0.platform)!, -$0.major, -$0.minor) < (platforms.firstIndex(of: $1.platform)!, -$1.major, -$1.minor)
		}
		glossary = contents.glossary.sorted { $0.letter < $1.letter }
		wordOfTheDay = contents.wordOfTheDay
		let groupOrder = Wallpaper.Group.allCases
		wallpaperCollections = contents.wallpaperCollections.sorted {
			(groupOrder.firstIndex(of: $0.group) ?? 0) < (groupOrder.firstIndex(of: $1.group) ?? 0)
		}
		wallpapers = wallpaperCollections.flatMap(\.wallpapers)
		environments = contents.environments
		wallpapersByID = Dictionary(uniqueKeysWithValues: wallpapers.map { ($0.id, $0) })
		var byDevice: [String: [Wallpaper]] = [:]
		var bySystem: [String: [Wallpaper]] = [:]
		for wallpaper in wallpapers {
			for id in wallpaper.deviceIDs { byDevice[id, default: []].append(wallpaper) }
			for id in wallpaper.systemIDs { bySystem[id, default: []].append(wallpaper) }
		}
		wallpapersByDevice = byDevice
		wallpapersBySystem = bySystem
		wallpapersByGroup = Dictionary(uniqueKeysWithValues: wallpaperCollections.map { ($0.group, $0.wallpapers) })
		leaders = contents.leadership.flatMap(\.leaders)
		leadersByID = Dictionary(uniqueKeysWithValues: leaders.map { ($0.id, $0) })
		let headings = Service.Category.allCases
		services = contents.services.sorted {
			(headings.firstIndex(of: $0.category)!, $0.order, $0.name) < (headings.firstIndex(of: $1.category)!, $1.order, $1.name)
		}
		repairsByID = Dictionary(contents.repairs.flatMap(\.costs).map { ($0.id, $0) }) { first, _ in first }
		devices = contents.devices.sorted { ($0.released ?? "", $1.name) > ($1.released ?? "", $0.name) }
		performance = ChipPerformance(devices: devices, parts: contents.parts)
		// Found once here, not on every read: the sidebar and Collection ask for it on each change.
		currentDevice = CurrentDevice.match(in: devices)
		devicesByID = Dictionary(uniqueKeysWithValues: contents.devices.map { ($0.id, $0) })
		categories = Set(devices.map(\.category))
		devicesByCategory = Dictionary(grouping: devices, by: \.category)
		partsByKind = Dictionary(grouping: parts.values, by: \.type).reduce(into: [:]) { $0[$1.key] = Self.sorted($1.value, kind: $1.key) }
		let support = devices.reduce(into: [String: Support]()) { $0[$1.id] = Support($1) }
		supportByDevice = support
		// A closure can't read `devices` from `self` until every property is set, so it gets its own copy.
		let allDevices = devices
		devicesBySystem = systems.reduce(into: [:]) { result, system in
			result[system.id] = allDevices.filter { support[$0.id]?.includes(system) == true }
		}

		var rows: [String: [SpecRow]] = [:]
		var users: [String: [String]] = [:]
		for device in devices {
			let deviceRows = Self.makeRows(for: device, properties: properties, parts: parts)
			rows[device.id] = deviceRows
			for row in deviceRows where row.property.type == .link || row.property.type == .links {
				for id in row.value.strings where id != "none" { users[id, default: []].append(device.id) }
			}
		}
		rowsByDevice = rows
		rowLookup = rows.mapValues { Dictionary($0.map { ($0.id, $0) }) { first, _ in first } }
		deviceIDsByPart = users
		variantsByGroup = Dictionary(grouping: devices.filter { $0.variantGroup != nil }) { $0.variantGroup!.id }
			.mapValues { group in
				group.sorted { ($0.variantGroup?.label ?? $0.name).localizedStandardCompare($1.variantGroup?.label ?? $1.name) == .orderedAscending }
			}
	}

	/// Every photo the app shows from the web, for fetching them all at startup.
	var imageURLs: [URL] {
		let photos = devices.flatMap { $0.images ?? [] }.compactMap(\.value)
		let icons = systems.compactMap(\.icon.value)
		return Array(Set(photos + icons))
	}

	func device(_ id: String) -> Device? { devicesByID[id] }
	func devices(in category: DeviceCategory) -> [Device] { devicesByCategory[category.rawValue] ?? [] }
	/// All variants sharing this device's variant group, or empty when the device has no variants.
	func variants(of device: Device) -> [Device] {
		guard let groupID = device.variantGroup?.id else { return [] }
		let group = variantsByGroup[groupID] ?? []
		return group.count > 1 ? group : []
	}

	func variants(inGroup id: String) -> [Device] { variantsByGroup[id] ?? [] }
	func rows(for device: Device) -> [SpecRow] { rowsByDevice[device.id] ?? [] }
	func row(_ id: String, for device: Device) -> SpecRow? { rowLookup[device.id]?[id] }
	func devices(using part: Part) -> [Device] { (deviceIDsByPart[part.id] ?? []).compactMap(device) }

	func parts(_ kind: Part.Kind) -> [Part] { partsByKind[kind] ?? [] }

	private static func sorted(_ matching: [Part], kind: Part.Kind) -> [Part] {
		// Band families keep the chart's order, which groups them by maker.
		if kind == .band {
			return matching.sorted { ($0.chart?.order ?? .max, $0.name) < ($1.chart?.order ?? .max, $1.name) }
		}
		return matching.sorted { $0.name.localizedStandardCompare($1.name) == .orderedDescending }
	}

	func parts(in kinds: [Part.Kind]) -> [Part] {
		kinds.flatMap(parts)
	}

	func system(_ id: String) -> OperatingSystem? { systemsByID[id] }
	func wallpaper(_ id: String) -> Wallpaper? { wallpapersByID[id] }
	func wallpapers(for device: Device) -> [Wallpaper] { wallpapersByDevice[device.id] ?? [] }
	func wallpapers(for system: OperatingSystem) -> [Wallpaper] { wallpapersBySystem[system.id] ?? [] }
	func wallpapers(in group: Wallpaper.Group) -> [Wallpaper] { wallpapersByGroup[group] ?? [] }
	/// The kinds of device a wallpaper came on, such as "iphone", from its devices and systems.
	func deviceCategories(for wallpaper: Wallpaper) -> Set<String> {
		var categories = Set(wallpaper.deviceIDs.compactMap { device($0)?.category })
		for (group, category) in [(Wallpaper.Group.iphone, "iphone"), (.ipad, "ipad"), (.mac, "mac")]
			where wallpapers(in: group).contains(where: { $0.id == wallpaper.id })
		{
			categories.insert(category)
		}
		for (prefix, category) in [("ios-", "iphone"), ("ipados-", "ipad"), ("macos-", "mac")]
			where wallpaper.systemIDs.contains(where: { $0.hasPrefix(prefix) })
		{
			categories.insert(category)
		}
		return categories
	}

	func event(_ id: String) -> PastEvent? { events.first { $0.id == id } }
	/// The keynote or press release where this device was announced.
	func event(for device: Device) -> PastEvent? { eventByDevice[device.id] }
	func confirmedEvent(_ id: String) -> ConfirmedEvent? { confirmedEvents.first { $0.id == id } }
	func upcomingEvent(_ id: String) -> UpcomingEvent? { upcomingEvents.first { $0.id == id } }
	func betaTimeline(_ id: String) -> BetaTimeline? { betaTimelines.first { $0.id == id } }
	func glossaryTerm(_ id: String) -> GlossaryTerm? { glossary.lazy.flatMap(\.terms).first { $0.id == id } }
	func leader(_ id: String) -> Leader? { leadersByID[id] }
	func environment(_ id: String) -> VisionEnvironment? { environments.first { $0.id == id } }
	/// What Apple charges to fix a device or part, when it prices any of its repairs in that region.
	func repairs(for id: String, in region: Region) -> RepairCosts? { repairsByID[id].flatMap { $0.hasPrices(in: region) ? $0 : nil } }
	func service(_ id: String) -> Service? { services.first { $0.id == id } }

	var executives: [Leader] { leaders.filter(\.isExecutive) }
	var boardOfDirectors: [Leader] { leaders.filter(\.isOnBoard) }

	func managers(of leader: Leader) -> [Leader] {
		leader.managerIDs.compactMap { leadersByID[$0] }
	}

	func directReports(of leader: Leader) -> [Leader] {
		leaders.filter { $0.managerIDs.contains(leader.id) }
	}

	func events(for leader: Leader) -> [PastEvent] {
		leader.eventIDs.compactMap { event($0) }.sorted { ($0.day, $0.id) > ($1.day, $1.id) }
	}

	func presenters(for event: PastEvent) -> [Leader] {
		leaders.filter { $0.eventIDs.contains(event.id) }
	}

	/// The timelines of a system's updates, newest first, such as iOS 27.4 and 27.3 for iOS 27.
	func betaTimelines(for system: OperatingSystem) -> [BetaTimeline] {
		betaTimelines.filter { $0.systemID == system.id }
	}

	/// The OS behind a device's value, such as "iOS 27.1".
	func system(named text: String) -> OperatingSystem? {
		OperatingSystem.Version(text).flatMap { version in systems.first { $0.key == version } }
	}

	/// Apple's other platforms' versions from the same year. This covers iOS 18 with macOS 15, and 26 with 26.
	func equivalents(of system: OperatingSystem) -> [OperatingSystem] {
		systems.filter { $0.year == system.year && $0.platform != system.platform }
	}

	/// The devices that shipped with this version.
	func devices(debutingWith system: OperatingSystem) -> [Device] {
		devices.filter { supportByDevice[$0.id]?.launch == system.key }
	}

	/// The devices whose range from `launchOS` to `latestOS` includes this version.
	func devices(supporting system: OperatingSystem) -> [Device] {
		devicesBySystem[system.id] ?? []
	}

	/// The version before this one on its line, which for iPadOS 13 is iOS 12, the last one iPads shared with iPhones.
	func previousVersion(of system: OperatingSystem) -> OperatingSystem? {
		let earlier = systems.filter { $0.platform == system.platform && $0.key.rank < system.key.rank }
		if let previous = earlier.max(by: { $0.key.rank < $1.key.rank }) {
			return previous
		}
		guard system.platform == .iPadOS else { return nil }
		return systems
			.filter { $0.platform == .iOS && $0.key.rank < system.key.rank }
			.max { $0.key.rank < $1.key.rank }
	}

	/// The devices that ran the version before this one but can't run this one.
	/// From iOS 13 on, iPads are left to iPadOS, so one that stopped at iOS 12 shows under iPadOS 13 alone.
	func devices(droppedBy system: OperatingSystem) -> [Device] {
		guard let previous = previousVersion(of: system) else { return [] }
		let current = Set(devices(supporting: system).map(\.id))
		return devices(supporting: previous).filter { device in
			guard !current.contains(device.id) else { return false }
			switch system.platform {
				case .iOS:
					return system.key.major < 13 || device.deviceCategory != .ipad
				case .iPadOS:
					return device.deviceCategory == .ipad
				case .macOS, .watchOS, .tvOS, .visionOS:
					return true
			}
		}
	}

	/// One supported range per product family (for example, "iPhone 14 Pro and later").
	nonisolated struct SupportedFamily: Identifiable, Hashable, Sendable {
		let id: String
		let earliest: Device
		let latest: Device
		let count: Int
		let includesLatestInFamily: Bool

		var label: String {
			if count == 1 { return earliest.name }
			return includesLatestInFamily ? "\(earliest.name) and later" : "\(earliest.name) to \(latest.name)"
		}
	}

	func supportedFamilies(for system: OperatingSystem) -> [SupportedFamily] {
		let grouped = Dictionary(grouping: devices(supporting: system)) { "\($0.category).\($0.family)" }
		let categories = DeviceCategory.allCases

		let families = grouped.compactMap { key, members -> SupportedFamily? in
			let sortedSupported = members.sorted { ($0.released ?? "", $0.name) < ($1.released ?? "", $1.name) }
			guard let earliest = sortedSupported.first, let latest = sortedSupported.last else { return nil }
			let allInFamily = devices
				.filter { $0.category == earliest.category && $0.family == earliest.family }
				.sorted { ($0.released ?? "", $0.name) < ($1.released ?? "", $1.name) }
			let includesLatest = latest.id == allInFamily.last?.id
			return SupportedFamily(
				id: key,
				earliest: earliest,
				latest: latest,
				count: sortedSupported.count,
				includesLatestInFamily: includesLatest
			)
		}

		return families.sorted { lhs, rhs in
			let leftCategory = lhs.earliest.deviceCategory
			let rightCategory = rhs.earliest.deviceCategory
			let leftCatIndex = leftCategory.flatMap { categories.firstIndex(of: $0) } ?? Int.max
			let rightCatIndex = rightCategory.flatMap { categories.firstIndex(of: $0) } ?? Int.max
			if leftCatIndex != rightCatIndex { return leftCatIndex < rightCatIndex }
			let order = leftCategory?.familyOrder ?? []
			let leftFamIndex = order.firstIndex(of: lhs.earliest.family) ?? Int.max
			let rightFamIndex = order.firstIndex(of: rhs.earliest.family) ?? Int.max
			if leftFamIndex != rightFamIndex { return leftFamIndex < rightFamIndex }
			return lhs.earliest.family.localizedStandardCompare(rhs.earliest.family) == .orderedAscending
		}
	}

	/// The first and last devices of one product family that work with a part, with every release between them working too.
	nonisolated struct CompatibleRange: Identifiable, Hashable, Sendable {
		/// Devices released together, such as both sizes of an iPad Pro.
		struct Release: Hashable, Sendable {
			let name: String
			let deviceID: String

			init?(_ devices: [Device]) {
				guard let first = devices.first else { return nil }
				deviceID = first.id
				let groups = Set(devices.map { $0.variantGroup?.id })
				let namesWithoutSize = Set(devices.map { $0.name.replacing(/\s[\d.]+-inch/, with: "") })
				if devices.count > 1, groups.count == 1, let group = first.variantGroup {
					name = group.name
				} else if devices.count > 1, namesWithoutSize.count == 1, let shared = namesWithoutSize.first {
					name = shared
				} else {
					name = first.name
				}
			}
		}

		let first: Release
		/// `nil` when only one release works.
		let last: Release?
		/// Whether the last one is the newest in its family.
		let includesNewest: Bool

		var id: String { first.deviceID }
	}

	/// The ranges of devices a part works with, by product family. A family has more than one range if a release in the middle doesn't work.
	func compatibleRanges(for part: Part) -> [CompatibleRange] {
		let compatible = Set(devices(using: part).map(\.id))
		// An iPad keyboard fits one screen size, so an iPad of another size released in between doesn't break a range.
		let fitsOneSize = part.type == .keyboard
		return DeviceCategory.allCases.flatMap { category in
			let families = Dictionary(grouping: devicesByCategory[category.rawValue] ?? [], by: \.family)
			return category.orderedFamilies(Set(families.keys)).flatMap { family -> [CompatibleRange] in
				let members = families[family] ?? []
				let sizes = Set(members.filter { compatible.contains($0.id) }.compactMap { $0.screenNumber("screenSize") })
				let releases = Dictionary(grouping: members) { $0.released ?? "" }
					.sorted { $0.key < $1.key }
				let relevant = releases.enumerated().compactMap { index, release -> (index: Int, devices: [Device])? in
					let working = release.value.filter { compatible.contains($0.id) }.sorted { $0.name < $1.name }
					let isSameSize = release.value.contains { $0.screenNumber("screenSize").map(sizes.contains) == true }
					return !fitsOneSize || !working.isEmpty || isSameSize ? (index, working) : nil
				}
				return relevant.split { $0.devices.isEmpty }.compactMap { run -> CompatibleRange? in
					guard let first = run.first.flatMap({ CompatibleRange.Release($0.devices) }) else { return nil }
					return CompatibleRange(
						first: first,
						last: run.count > 1 ? run.last.flatMap { CompatibleRange.Release($0.devices) } : nil,
						// Judged against every release in the family, including ones of other sizes.
						includesNewest: run.last?.index == releases.count - 1
					)
				}
			}
		}
	}

	/// The versions from a device's `launchOS` to its `latestOS`.
	private nonisolated struct Support: Sendable {
		let launch: OperatingSystem.Version?
		let latest: OperatingSystem.Version?

		init(_ device: Device) {
			func version(_ key: String) -> OperatingSystem.Version? {
				device.specs[key]?.value.string.flatMap(OperatingSystem.Version.init)
			}
			launch = version("launchOS")
			latest = version("latestOS")
		}

		/// iPads ran iOS until iPadOS 13 took over its numbering, so an iPad that launched with iOS 12 runs iOS 12 and iPadOS 13 on.
		func includes(_ system: OperatingSystem) -> Bool {
			guard let launch, let latest else { return false }
			let key = system.key
			let platformMatches: Bool = if launch.platform == .iOS, latest.platform == .iPadOS {
				key.platform == (key.major < 13 ? .iOS : .iPadOS)
			} else {
				key.platform == launch.platform
			}
			return platformMatches && (launch.rank ... max(launch.rank, latest.rank)).contains(key.rank)
		}
	}

	/// Whether any device in the catalogue can have this property, so iPad-only ones stay hidden until there are iPads.
	func isInUse(_ property: Property) -> Bool {
		// Upgrades are part of the row for the standard sizes.
		!property.key.hasSuffix("ToOrder") && categories.contains { property.applies(to: $0) }
	}

	/// Properties that make sense as a table column: one value per device.
	var columns: [Property] {
		properties.filter {
			!SpecVisibility.isAlwaysHidden($0)
				&& ($0.scope == .device || $0.scope == .screen)
				&& $0.key != "accessories"
				&& isInUse($0)
		}
	}

	func columns(for category: DeviceCategory) -> [Property] {
		properties.filter {
			!SpecVisibility.isAlwaysHidden($0)
				&& ($0.scope == .device || $0.scope == .screen)
				&& $0.key != "accessories"
				// Scores can't be compared across Geekbench versions, so only 6, which covers old and new devices alike.
				&& (!$0.key.hasPrefix("geekbench") || ["geekbenchSingleCore", "geekbenchMultiCore"].contains($0.key))
				&& $0.applies(to: category.rawValue)
		}
	}

	/// The columns the table can show: every spec at least one of these devices has.
	func tableOptions(for category: DeviceCategory) -> [Property] {
		let devices = devices.filter { $0.category == category.rawValue }
		return columns(for: category).filter { isKnown($0, forAnyOf: devices) }
	}

	func isKnown(_ property: Property, forAnyOf devices: [Device]) -> Bool {
		let id = Self.columnRowID(for: property)
		return devices.contains { row(id, for: $0)?.isKnown == true }
	}

	/// The row a table column shows. Screen columns use the main screen.
	static func columnRowID(for property: Property) -> String {
		property.scope == .screen ? "screen.0.\(property.key)" : property.key
	}

	private static func makeRows(for device: Device, properties: [Property], parts _: [String: Part]) -> [SpecRow] {
		func row(_ id: String, _ label: String, _ property: Property, _ spec: Spec?, _ sources: [String: Source], group: String? = nil) -> SpecRow {
			SpecRow(id: id, label: label, group: group, property: property, spec: spec, source: spec?.evidence?.first.flatMap { sources[$0.source] })
		}

		var rows: [SpecRow] = []

		for property in properties {
			switch property.scope {
				case .device:
					if property.key == "chip" {
						// Consolidate primary chip, co-processor, modem, wireless chip, and UWB chip into one Chips row.
						// Chip internals are never expanded onto the device page; each chip links to its own PartView.
						let chipKeys = ["chip", "coProcessor", "modem", "wirelessChip", "ultraWidebandChip"]
						var chipIDs: [String] = []
						var seen = Set<String>()
						for key in chipKeys {
							guard let spec = device.specs[key] else { continue }
							for id in spec.value.strings where id != "none" && seen.insert(id).inserted {
								chipIDs.append(id)
							}
						}
						if !chipIDs.isEmpty {
							let primary = device.specs["chip"]
							let combined = Spec(
								value: .array(chipIDs.map(JSONValue.string)),
								// One version would be wrong when it changes with storage, and the memory row gives each.
								variant: device.chipVersionDependsOnStorage ? nil : primary?.variant,
								note: primary?.note,
								evidence: primary?.evidence
							)
							let label = chipIDs.count > 1 ? "Chips" : "Chip"
							rows.append(row("chip", label, property, combined, device.sources))
						}
						continue
					}
					// Optional properties, such as closed height, only appear on devices that have them.
					guard let spec = device.specs[property.key] else { continue }
					rows.append(row(property.key, property.label, property, spec, device.sources))
				case .screen, .camera, .chip, .pencil, .keyboard, .configuration, .band, .airtag, .display, .remote, .accessory, .watchCase, .product, .chargingCase, .legacy:
					continue
			}
		}
		for (index, screen) in device.screens.enumerated() {
			for property in properties where property.scope == .screen && property.applies(to: device.category) {
				let group = device.screens.count > 1 ? screen.name : nil
				let label = (property.key == "refreshRate" && ["iphone", "ipad", "mac"].contains(device.category)) ? "ProMotion" : property.label
				rows.append(row("screen.\(index).\(property.key)", label, property, screen.specs[property.key], device.sources, group: group))
			}
		}
		let upgradeKeys = ["memory": "memoryToOrder", "storageOptions": "storageToOrder", "powerAdapter": "powerAdapterToOrder"]
		// Each Mac configuration lists its memory, storage and starting price without repeating chip internals.
		for (index, configuration) in (device.configurations ?? []).enumerated() {
			for property in properties where property.scope == .configuration {
				// The data keeps upgrades apart from standard sizes. People only need to know which sizes there are.
				if property.key.hasSuffix("ToOrder") { continue }
				guard var spec = configuration.specs[property.key] else { continue }
				if let key = upgradeKeys[property.key], let upgrades = configuration.specs[key]?.value.numbers, !upgrades.isEmpty, spec.value != .null {
					spec.value = .array(Set(spec.value.numbers + upgrades).sorted().map(JSONValue.number))
				}
				rows.append(row("configuration.\(index).\(property.key)", property.label, property, spec, device.sources, group: configuration.name))
			}
		}
		// Each Apple Watch case shows its own material, weight and price, grouped under its name.
		for (index, watchCase) in (device.cases ?? []).enumerated() {
			for property in properties where property.scope == .watchCase {
				guard let spec = watchCase.specs[property.key] else { continue }
				rows.append(row("case.\(index).\(property.key)", property.label, property, spec, device.sources, group: watchCase.name))
			}
		}
		// Each AirPods charging case shows its own port, charging and battery figures, grouped under its name.
		for (index, chargingCase) in (device.chargingCases ?? []).enumerated() {
			for property in properties where property.scope == .chargingCase {
				guard let spec = chargingCase.specs[property.key] else { continue }
				rows.append(row("chargingCase.\(index).\(property.key)", property.label, property, spec, device.sources, group: chargingCase.name))
			}
		}
		if let property = properties.first(where: { $0.key == "megapixels" }) {
			for camera in device.cameras {
				var cameraRow = row("camera.\(camera.id)", "\(camera.name) Camera", property, camera.specs["megapixels"], device.sources)
				cameraRow.displayText = device.cameraLabel(for: camera)
				rows.append(cameraRow)
			}
		}
		return rows
	}
}
