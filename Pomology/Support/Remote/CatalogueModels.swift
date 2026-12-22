import Foundation
import OSLog

/// Resolves and fetches official Apple 3D `.usdz` models for devices and parts.
/// Models kept offline via Downloads open immediately; otherwise each model is fetched on demand and cached.
nonisolated enum CatalogueModels {
	struct Option: Identifiable, Hashable, Sendable {
		let label: String
		let entry: RemoteCatalogue.ModelEntry

		var id: String { entry.asset }
	}

	/// Resolved 3D models for a device, including when they come from another variant in the same group.
	struct Resolved: Hashable, Sendable {
		let options: [Option]
		/// The device the 3D models belong to (either the requested device or a sibling variant).
		let device: Device
		/// Short label for the variant shown when it differs physically from the requested device (e.g. "13-inch" or "Pro").
		let variantLabel: String?
	}

	private static let downloads = Downloads()
	private static let logger = Logger(subsystem: "Pomology", category: "Models")

	/// Available 3D models for a device, filtered and ordered to match its finishes where possible.
	static func options(for device: Device) -> [Option] {
		guard let folder = folderPath(for: device) else { return [] }
		let entries = entries(in: folder)
		guard !entries.isEmpty else { return [] }
		return orderedOptions(entries, preferredFinishes: device.finishes.map(\.name))
	}

	/// Available 3D models for a device, falling back to another variant in the same group when only that variant has models.
	static func resolved(for device: Device, variants: [Device] = []) -> Resolved? {
		let direct = options(for: device)
		if !direct.isEmpty {
			return Resolved(options: direct, device: device, variantLabel: nil)
		}
		let candidates: [(device: Device, options: [Option])] = variants
			.filter { $0.id != device.id }
			.compactMap { sibling in
				let opts = options(for: sibling)
				return opts.isEmpty ? nil : (sibling, opts)
			}
		guard !candidates.isEmpty else { return nil }

		// Prefer a physically identical variant first; otherwise pick the closest matching label (e.g. same chip tier).
		let chosen = candidates.first { hasSameDimensions(device, $0.device) }
			?? bestMatchingCandidate(for: device, from: candidates)

		if hasSameDimensions(device, chosen.device) {
			return Resolved(options: chosen.options, device: chosen.device, variantLabel: nil)
		}

		// When several variants share the same fallback models (e.g. 14-inch M5 Pro and 14-inch M5 Max),
		// use the part of their labels they have in common (e.g. "14-inch").
		let matching = candidates.filter { $0.options == chosen.options || hasSameDimensions(chosen.device, $0.device) }
		let label = sharedLabel(of: matching.map(\.device))
			?? chosen.device.variantGroup?.label
			?? chosen.device.name
		return Resolved(options: chosen.options, device: chosen.device, variantLabel: label)
	}

	private static func hasSameDimensions(_ first: Device, _ second: Device) -> Bool {
		guard let h1 = first.specs["height"]?.value.number,
		      let w1 = first.specs["width"]?.value.number,
		      let d1 = first.specs["depth"]?.value.number,
		      let h2 = second.specs["height"]?.value.number,
		      let w2 = second.specs["width"]?.value.number,
		      let d2 = second.specs["depth"]?.value.number
		else { return false }
		return h1 == h2 && w1 == w2 && d1 == d2
	}

	private static func labelParts(of device: Device) -> [String] {
		guard let label = device.variantGroup?.label else { return [] }
		return label.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
	}

	private static func bestMatchingCandidate(
		for device: Device,
		from candidates: [(device: Device, options: [Option])]
	) -> (device: Device, options: [Option]) {
		let targetParts = Set(labelParts(of: device))
		guard !targetParts.isEmpty else { return candidates[0] }
		return candidates.max { lhs, rhs in
			let lhsOverlap = Set(labelParts(of: lhs.device)).intersection(targetParts).count
			let rhsOverlap = Set(labelParts(of: rhs.device)).intersection(targetParts).count
			return lhsOverlap < rhsOverlap
		} ?? candidates[0]
	}

	private static func sharedLabel(of devices: [Device]) -> String? {
		guard devices.count > 1 else { return nil }
		let partLists = devices.map(labelParts)
		guard let first = partLists.first, !first.isEmpty else { return nil }
		let rest = partLists.dropFirst().map(Set.init)
		let common = first.filter { part in rest.allSatisfy { $0.contains(part) } }
		return common.isEmpty ? nil : common.joined(separator: ", ")
	}

	/// Available 3D models for a part (such as a Display or AirTag).
	static func options(for part: Part) -> [Option] {
		guard let folder = folderPath(for: part) else { return [] }
		let entries = entries(in: folder)
		guard !entries.isEmpty else { return [] }
		return orderedOptions(entries, preferredFinishes: part.finishes?.map(\.name) ?? [])
	}

	/// Returns a local `.usdz` file URL for Quick Look, using the offline copy or cache when present and downloading on demand otherwise.
	static func file(for entry: RemoteCatalogue.ModelEntry, displayName: String) async -> URL? {
		let source: URL?
		let offline = CatalogueFiles.offlineModelURL(for: entry)
		let cached = CatalogueFiles.cachedModelURL(for: entry)
		if FileManager.default.fileExists(atPath: offline.path) {
			source = offline
		} else if FileManager.default.fileExists(atPath: cached.path) {
			source = cached
		} else {
			source = await downloads.fetch(entry, to: cached)
		}
		guard let source else { return nil }
		return previewURL(linking: source, hash: entry.hash, ext: entry.ext, displayName: displayName)
	}

	// MARK: Matching

	private static func entries(in folder: String) -> [RemoteCatalogue.ModelEntry] {
		let prefix = folder + "/"
		return CatalogueFiles.modelIndex().models.values
			.filter { entry in
				entry.asset.hasPrefix(prefix) && !entry.asset.dropFirst(prefix.count).contains("/")
			}
			.sorted { $0.asset < $1.asset }
	}

	private static func orderedOptions(_ entries: [RemoteCatalogue.ModelEntry], preferredFinishes: [String]) -> [Option] {
		let byLabel: [(label: String, entry: RemoteCatalogue.ModelEntry)] = entries.map { entry in
			let raw = (entry.asset as NSString).lastPathComponent
			return (raw == "Product" ? "3D Model" : raw, entry)
		}
		if byLabel.count == 1 {
			return [Option(label: byLabel[0].label, entry: byLabel[0].entry)]
		}
		guard !preferredFinishes.isEmpty else {
			return byLabel.map { Option(label: $0.label, entry: $0.entry) }
		}
		// Keep only finishes this device actually shipped in when at least one matches (e.g. M4 MacBook Air vs M3 Space Grey).
		let normalized = Dictionary(uniqueKeysWithValues: byLabel.map { (normalize($0.label), $0) })
		let matched = preferredFinishes.compactMap { finish -> Option? in
			guard let hit = normalized[normalize(finish)] else { return nil }
			return Option(label: finish, entry: hit.entry)
		}
		return matched.isEmpty ? byLabel.map { Option(label: $0.label, entry: $0.entry) } : matched
	}

	private static func normalize(_ name: String) -> String {
		name.lowercased()
			.replacingOccurrences(of: "(", with: "")
			.replacingOccurrences(of: ")", with: "")
			.replacingOccurrences(of: "gray", with: "grey")
			.trimmingCharacters(in: .whitespacesAndNewlines)
	}

	private static func folderPath(for device: Device) -> String? {
		let categoryFolder: String
		switch device.category {
			case "iphone": categoryFolder = "iPhone"
			case "ipad": categoryFolder = "iPad"
			case "mac": categoryFolder = "Mac"
			case "watch": categoryFolder = "Watch"
			case "airpods": categoryFolder = "AirPods"
			case "ipod": categoryFolder = "iPod"
			case "homepod": categoryFolder = "HomePod"
			case "appletv": categoryFolder = "Apple TV"
			case "homeview": categoryFolder = "HomeView"
			case "vision": categoryFolder = "Vision"
			default: return nil
		}

		let direct = "Devices/\(categoryFolder)/\(device.name)"
		if !entries(in: direct).isEmpty {
			return direct
		}

		// Folders say "2nd generation" where the catalogue says "2nd gen".
		let spelledOut = "Devices/\(categoryFolder)/\(spelledOutGeneration(device.name))"
		if !entries(in: spelledOut).isEmpty {
			return spelledOut
		}

		if let shared = sharedFolders[device.name] {
			return entries(in: shared).isEmpty ? nil : shared
		}

		switch device.category {
			case "watch":
				// Strip trailing case size such as " (46mm)" or " (49mm)".
				let stripped = device.name.replacing(/\s*\(\d+mm\)$/, with: "")
				if let shared = sharedFolders[stripped] {
					return entries(in: shared).isEmpty ? nil : shared
				}
				let path = "Devices/Watch/\(spelledOutGeneration(stripped))"
				return entries(in: path).isEmpty ? nil : path

			case "mac":
				let name = device.name
				if name.hasPrefix("iMac (24-inch") { return "Devices/Mac/iMac (24-inch)" }
				if name.hasPrefix("Mac mini (M4") || name.hasPrefix("Mac mini (M6") { return "Devices/Mac/Mac mini (M4)" }
				if name.hasPrefix("Mac Studio") { return "Devices/Mac/Mac Studio" }
				// The model is the 2019 tower, which the 2023 tower shares. The rack and older Mac Pros look different.
				if name == "Mac Pro (2019)" || name == "Mac Pro (2023)" { return "Devices/Mac/Mac Pro" }
				// The same enclosure in different colours, so each set has its own model (see Tools/merge_models.py).
				if name.hasPrefix("MacBook Air (13-inch, M2") || name.hasPrefix("MacBook Air (13-inch, M3") {
					return "Devices/Mac/MacBook Air (13-inch, Flat Edge)"
				}
				if name.hasPrefix("MacBook Air (13-inch, M4") || name.hasPrefix("MacBook Air (13-inch, M5") {
					return "Devices/Mac/MacBook Air (13-inch, M4)"
				}
				if name.hasPrefix("MacBook Air (15-inch") { return "Devices/Mac/MacBook Air (15-inch, Flat Edge)" }
				if name.hasPrefix("MacBook Pro (13-inch") { return "Devices/Mac/MacBook Pro (13-inch, Touch Bar)" }
				if name.hasPrefix("MacBook Pro (14-inch, PROLED XDR") { return "Devices/Mac/MacBook Pro (14-inch, PROLED XDR)" }
				// M1, M2 and the base M3 came in Space Grey; M3 Pro and everything later in Space Black.
				if name.hasPrefix("MacBook Pro (14-inch, M1")
					|| name.hasPrefix("MacBook Pro (14-inch, M2")
					|| name == "MacBook Pro (14-inch, M3)"
				{
					return "Devices/Mac/MacBook Pro (14-inch, Liquid Retina XDR)"
				}
				if name.hasPrefix("MacBook Pro (14-inch") { return "Devices/Mac/MacBook Pro (14-inch, M3 Pro)" }
				if name.hasPrefix("MacBook Pro (16-inch, M1") || name.hasPrefix("MacBook Pro (16-inch, M2") {
					return "Devices/Mac/MacBook Pro (16-inch, Liquid Retina XDR)"
				}
				if name.hasPrefix("MacBook Pro (16-inch, M") { return "Devices/Mac/MacBook Pro (16-inch, M3 Pro)" }
				return nil

			case "airpods":
				if device.name.hasPrefix("AirPods 4") { return "Devices/AirPods/AirPods 4" }
				// AirPods 4 and AirPods 5 are byte-identical, so they share one model.
				if device.name.hasPrefix("AirPods 5") { return "Devices/AirPods/AirPods 4" }
				if device.name == "AirPods Max 2" { return "Devices/AirPods/AirPods Max (USB-C)" }
				return nil

			case "ipad":
				if device.name == "iPad Air 13-inch (M4)" { return "Devices/iPad/iPad Air 13-inch (M3)" }
				return nil

			default:
				return nil
		}
	}

	private static func folderPath(for part: Part) -> String? {
		let folder: String
		switch part.type {
			case .display: folder = "Displays"
			case .airtag: folder = "AirTags"
			default: return nil
		}
		let direct = "Devices/\(folder)/\(part.name)"
		if !entries(in: direct).isEmpty {
			return direct
		}
		let spelledOut = "Devices/\(folder)/\(spelledOutGeneration(part.name))"
		if !entries(in: spelledOut).isEmpty {
			return spelledOut
		}
		if part.type == .display, part.name.hasPrefix("Studio Display (") {
			return "Devices/Displays/Studio Display"
		}
		return nil
	}

	/// Devices that share another device's model folder because their enclosure and colours are the same.
	/// Keys are device names, or names without the case size for Watch. Only used when the device has no folder of its own.
	private static let sharedFolders: [String: String] = [
		// iPad: same dimensions, ports, cameras and finishes (see Assets/Data/Devices/iPad).
		"iPad Pro 13-inch (M5)": "Devices/iPad/iPad Pro 13-inch (M4)",
		"iPad Air 13-inch (M2)": "Devices/iPad/iPad Air 13-inch (M3)",
		"iPad (A16)": "Devices/iPad/iPad (10th generation)",
		"iPad (7th gen)": "Devices/iPad/iPad (8th generation)",
		"iPad Pro 11-inch (3rd gen)": "Devices/iPad/iPad Pro 11-inch (4th generation)",
		"iPad Pro 12.9-inch (5th gen)": "Devices/iPad/iPad Pro 12.9-inch (6th generation)",
		"iPad mini (6th gen)": "Devices/iPad/iPad mini (A17 Pro)",
		// Watch: same case size and finishes (see Assets/Data/Devices/Watch).
		"Apple Watch Series 2 (38mm)": "Devices/Watch/Apple Watch Series 3",
		"Apple Watch Series 4": "Devices/Watch/Apple Watch Series 5",
		"Apple Watch Series 9": "Devices/Watch/Apple Watch Series 8",
		"Apple Watch Series 11": "Devices/Watch/Apple Watch Series 10",
		"Apple Watch Ultra 3": "Devices/Watch/Apple Watch Ultra 2",
		"Apple Watch Ultra 4": "Devices/Watch/Apple Watch Ultra 2",
		// Apple TV: identical enclosures (see Assets/Data/Devices).
		"Apple TV 4K (4th gen)": "Devices/Apple TV/Apple TV 4K (3rd generation)",
	]

	/// Turns "(2nd gen)" into "(2nd generation)", the spelling model folders use.
	private static func spelledOutGeneration(_ name: String) -> String {
		name.replacingOccurrences(of: " gen)", with: " generation)")
	}

	/// Hard-links the `.usdz` under a readable filename so Quick Look shows the device name rather than a hash.
	private static func previewURL(linking source: URL, hash: String, ext: String, displayName: String) -> URL {
		let safeName = displayName
			.replacingOccurrences(of: "/", with: "-")
			.replacingOccurrences(of: ":", with: "-")
		let dir = CatalogueFiles.modelCache.appending(path: "Preview/\(hash)", directoryHint: .isDirectory)
		let link = dir.appending(path: "\(safeName).\(ext)")
		if FileManager.default.fileExists(atPath: link.path) {
			return link
		}
		do {
			try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
			try FileManager.default.linkItem(at: source, to: link)
			return link
		} catch {
			return source
		}
	}

	// MARK: Downloads

	private actor Downloads {
		private var inFlight: [String: Task<URL?, Never>] = [:]
		private let session: URLSession

		init() {
			let configuration = URLSessionConfiguration.default
			configuration.urlCache = nil
			configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
			configuration.timeoutIntervalForRequest = 30
			configuration.waitsForConnectivity = false
			session = URLSession(configuration: configuration)
		}

		func fetch(_ entry: RemoteCatalogue.ModelEntry, to destination: URL) async -> URL? {
			if let existing = inFlight[entry.hash] {
				return await existing.value
			}
			let session = session
			let task = Task<URL?, Never> {
				do {
					let (temporary, response) = try await session.download(from: RemoteCatalogue.objectURL(entry.hash))
					guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
					let data = try Data(contentsOf: temporary, options: .mappedIfSafe)
					guard RemoteCatalogue.blobHash(data) == entry.hash else { return nil }
					try? FileManager.default.removeItem(at: destination)
					try FileManager.default.moveItem(at: temporary, to: destination)
					return destination
				} catch {
					CatalogueModels.logger.error("Couldn't download 3D model \(entry.asset): \(error)")
					return nil
				}
			}
			inFlight[entry.hash] = task
			let result = await task.value
			inFlight[entry.hash] = nil
			return result
		}
	}
}
