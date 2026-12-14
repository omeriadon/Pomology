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

	var value: JSONValue { spec?.value ?? .null }
	var isKnown: Bool { value != .null }
}

/// Everything in the bundled catalogue. It never changes while the app runs.
nonisolated struct Catalogue: Sendable {
	let sections: [PropertySection]
	let properties: [Property]
	let devices: [Device]
	let groups: [DeviceGroup]
	let parts: [String: Part]
	/// Newest year first, then by platform.
	let systems: [OperatingSystem]
	private let systemsByID: [String: OperatingSystem]
	private let devicesByID: [String: Device]
	private let groupsByID: [String: DeviceGroup]
	private let groupByDeviceID: [String: DeviceGroup]
	private let rowsByDevice: [String: [SpecRow]]
	private let rowLookup: [String: [String: SpecRow]]
	private let deviceIDsByPart: [String: [String]]
	/// The kinds of device in the catalogue, such as `iphone`.
	private let categories: Set<String>

	static let bundled = Catalogue(files: Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? [])

	init(files: [URL]) {
		struct Header: Decodable { let kind: String? }

		let decoder = JSONDecoder()
		var list = PropertyList(sections: [], properties: [])
		var devices: [Device] = []
		var parts: [String: Part] = [:]
		var systems: [OperatingSystem] = []
		for file in files {
			do {
				let data = try Data(contentsOf: file)
				switch try decoder.decode(Header.self, from: data).kind {
					case "properties": list = try decoder.decode(PropertyList.self, from: data)
					case "device": try devices.append(decoder.decode(Device.self, from: data))
					case "part":
						let part = try decoder.decode(Part.self, from: data)
						parts[part.id] = part
					case "system": try systems.append(decoder.decode(OperatingSystem.self, from: data))
					default: break
				}
			} catch {
				Logger(subsystem: "Pomology", category: "Catalogue").fault("Couldn't read \(file.lastPathComponent): \(error)")
				assertionFailure("Couldn't read \(file.lastPathComponent): \(error)")
			}
		}

		sections = list.sections
		properties = list.properties
		self.parts = parts
		let order = OperatingSystem.Platform.allCases
		self.systems = systems.sorted {
			($1.year ?? 0, order.firstIndex(of: $0.platform)!) < ($0.year ?? 0, order.firstIndex(of: $1.platform)!)
		}
		systemsByID = Dictionary(uniqueKeysWithValues: systems.map { ($0.id, $0) })
		self.devices = devices.sorted { ($0.released ?? "", $1.name) > ($1.released ?? "", $0.name) }
		devicesByID = Dictionary(uniqueKeysWithValues: devices.map { ($0.id, $0) })
		categories = Set(devices.map(\.category))

		let groupedDevices = Dictionary(grouping: self.devices, by: \.groupID)
		var builtGroups: [DeviceGroup] = []
		var byGroupID: [String: DeviceGroup] = [:]
		var byMemberID: [String: DeviceGroup] = [:]
		for (_, members) in groupedDevices {
			let sorted = members.sorted {
				let leftSize = $0.screens.first?.specs["screenSize"]?.value.number ?? $0.specs["caseSize"]?.value.number ?? 0
				let rightSize = $1.screens.first?.specs["screenSize"]?.value.number ?? $1.specs["caseSize"]?.value.number ?? 0
				return ($0.sizeOrder, leftSize, $0.name) < ($1.sizeOrder, rightSize, $1.name)
			}
			let primary = sorted[0]
			let id = sorted.count > 1 ? primary.groupID : primary.id
			let name = sorted.count > 1 ? (primary.sizeGroup?.name ?? primary.name) : primary.name
			let group = DeviceGroup(id: id, name: name, variants: sorted)
			builtGroups.append(group)
			byGroupID[group.id] = group
			for variant in sorted {
				byMemberID[variant.id] = group
			}
		}
		groups = builtGroups.sorted { ($0.released ?? "", $1.name) > ($1.released ?? "", $0.name) }
		groupsByID = byGroupID
		groupByDeviceID = byMemberID

		var rows: [String: [SpecRow]] = [:]
		var users: [String: [String]] = [:]
		for device in self.devices {
			let deviceRows = Self.makeRows(for: device, properties: list.properties, parts: parts)
			rows[device.id] = deviceRows
			for row in deviceRows where row.property.type == .link || row.property.type == .links {
				for id in row.value.strings where id != "none" { users[id, default: []].append(device.id) }
			}
		}
		rowsByDevice = rows
		rowLookup = rows.mapValues { Dictionary($0.map { ($0.id, $0) }) { first, _ in first } }
		deviceIDsByPart = users
	}

	var currentDevice: Device? { CurrentDevice.device(in: self) }

	/// Every photo the app shows from the web, for fetching them all at startup.
	var imageURLs: [URL] {
		let photos = devices.flatMap { $0.images ?? [] }.compactMap(\.value)
		let icons = systems.compactMap(\.icon.value)
		return Array(Set(photos + icons))
	}

	func device(_ id: String) -> Device? { devicesByID[id] }
	func group(_ id: String) -> DeviceGroup? { groupsByID[id] ?? groupByDeviceID[id] }
	func devices(in category: DeviceCategory) -> [Device] { devices.filter { $0.category == category.rawValue } }
	func groups(in category: DeviceCategory) -> [DeviceGroup] { groups.filter { $0.category == category.rawValue } }
	func rows(for device: Device) -> [SpecRow] { rowsByDevice[device.id] ?? [] }
	func row(_ id: String, for device: Device) -> SpecRow? { rowLookup[device.id]?[id] }
	func devices(using part: Part) -> [Device] { (deviceIDsByPart[part.id] ?? []).compactMap(device) }
	func groupEntries(using part: Part) -> [(group: DeviceGroup, matching: [Device])] {
		let matchedIDs = Set(deviceIDsByPart[part.id] ?? [])
		return groups.compactMap { group in
			let matching = group.variants.filter { matchedIDs.contains($0.id) }
			return matching.isEmpty ? nil : (group, matching)
		}
	}

	func parts(_ kind: Part.Kind) -> [Part] {
		parts.values.filter { $0.type == kind }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedDescending }
	}

	func parts(in kinds: [Part.Kind]) -> [Part] {
		kinds.flatMap(parts)
	}

	func system(_ id: String) -> OperatingSystem? { systemsByID[id] }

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
		devices.filter { version("launchOS", of: $0) == system.key }
	}

	/// Grouped devices where any size shipped with this version.
	func groups(debutingWith system: OperatingSystem) -> [DeviceGroup] {
		groups.filter { group in
			group.variants.contains { version("launchOS", of: $0) == system.key }
		}
	}

	/// The devices whose range from `launchOS` to `latestOS` includes this version.
	func devices(supporting system: OperatingSystem) -> [Device] {
		devices.filter { device in
			runs(system, device: device)
		}
	}

	/// One supported range per product family (for example, "iPhone 14 Pro and later").
	nonisolated struct SupportedFamily: Identifiable, Hashable, Sendable {
		let id: String
		let earliest: DeviceGroup
		let latest: DeviceGroup
		let count: Int
		let includesLatestInFamily: Bool

		var label: String {
			if count == 1 { return earliest.name }
			return includesLatestInFamily ? "\(earliest.name) and later" : "\(earliest.name) to \(latest.name)"
		}
	}

	func supportedFamilies(for system: OperatingSystem) -> [SupportedFamily] {
		let supported = groups.filter { group in
			group.variants.contains { device in
				runs(system, device: device)
			}
		}
		let grouped = Dictionary(grouping: supported) { "\($0.category).\($0.family)" }
		let categories = DeviceCategory.allCases

		let families = grouped.compactMap { key, members -> SupportedFamily? in
			let sortedSupported = members.sorted { ($0.released ?? "", $0.name) < ($1.released ?? "", $1.name) }
			guard let earliest = sortedSupported.first, let latest = sortedSupported.last else { return nil }
			let allInFamily = groups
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

	/// Whether this version falls between the device's `launchOS` and `latestOS`.
	/// iPads ran iOS until iPadOS 13 took over its numbering, so an iPad that launched with iOS 12 runs iOS 12 and iPadOS 13 on.
	private func runs(_ system: OperatingSystem, device: Device) -> Bool {
		guard let launch = version("launchOS", of: device), let latest = version("latestOS", of: device) else { return false }
		let key = system.key
		let platformMatches: Bool
		if launch.platform == .iOS, latest.platform == .iPadOS {
			platformMatches = key.platform == (key.major < 13 ? .iOS : .iPadOS)
		} else {
			platformMatches = key.platform == launch.platform
		}
		return platformMatches && (launch.rank ... max(launch.rank, latest.rank)).contains(key.rank)
	}

	private func version(_ key: String, of device: Device) -> OperatingSystem.Version? {
		device.specs[key]?.value.string.flatMap(OperatingSystem.Version.init)
	}

	/// Whether any device in the catalogue can have this property, so iPad-only ones stay hidden until there are iPads.
	func isInUse(_ property: Property) -> Bool {
		categories.contains { property.applies(to: $0) }
	}

	/// Properties that make sense as a table column: one value per device.
	var columns: [Property] {
		properties.filter { ($0.scope == .device || $0.scope == .screen) && $0.key != "accessories" && isInUse($0) }
	}

	func columns(for category: DeviceCategory) -> [Property] {
		properties.filter { ($0.scope == .device || $0.scope == .screen) && $0.key != "accessories" && $0.applies(to: category.rawValue) }
	}

	/// The row a table column shows. Screen columns use the main screen.
	static func columnRowID(for property: Property) -> String {
		property.scope == .screen ? "screen.0.\(property.key)" : property.key
	}

	private static func makeRows(for device: Device, properties: [Property], parts: [String: Part]) -> [SpecRow] {
		func row(_ id: String, _ label: String, _ property: Property, _ spec: Spec?, _ sources: [String: Source], group: String? = nil) -> SpecRow {
			SpecRow(id: id, label: label, group: group, property: property, spec: spec, source: spec?.evidence?.first.flatMap { sources[$0.source] })
		}

		let chip = device.chipID.flatMap { parts[$0] }
		let variantID = device.specs["chip"]?.variant
		let variant = chip?.variants?.first { $0.id == variantID }
		var rows: [SpecRow] = []

		for property in properties {
			switch property.scope {
				case .device:
					// Optional properties, such as closed height, only appear on devices that have them.
					guard let spec = device.specs[property.key] else { continue }
					rows.append(row(property.key, property.label, property, spec, device.sources))
					if property.key == "chip", let chip {
						for chipProperty in properties where chipProperty.scope == .chip {
							guard let spec = variant?.specs[chipProperty.key] ?? chip.specs[chipProperty.key] else { continue }
							rows.append(row("chip.\(chipProperty.key)", chipProperty.label, chipProperty, spec, chip.sources))
						}
					}
				case .screen, .camera, .chip, .pencil, .keyboard, .configuration, .band, .watchCase, .product, .chargingCase:
					continue
			}
		}
		for (index, screen) in device.screens.enumerated() {
			for property in properties where property.scope == .screen && property.applies(to: device.category) {
				let group = device.screens.count > 1 ? screen.name : nil
				rows.append(row("screen.\(index).\(property.key)", property.label, property, screen.specs[property.key], device.sources, group: group))
			}
		}
		// Each Mac configuration is one version of its chip, so it shows that version's cores alongside its memory and storage.
		for (index, configuration) in (device.configurations ?? []).enumerated() {
			let version = chip?.variants?.first { $0.id == configuration.id }
			for property in properties {
				switch property.scope {
					case .configuration:
						guard let spec = configuration.specs[property.key] else { continue }
						rows.append(row("configuration.\(index).\(property.key)", property.label, property, spec, device.sources, group: configuration.name))
					case .chip:
						guard let chip, let spec = version?.specs[property.key] else { continue }
						rows.append(row("configuration.\(index).chip.\(property.key)", property.label, property, spec, chip.sources, group: configuration.name))
					default:
						continue
				}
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
				rows.append(row("camera.\(camera.id)", "\(camera.name) Camera", property, camera.specs["megapixels"], device.sources))
			}
		}
		return rows
	}
}
