import Foundation

/// Where the catalogue's files are on this device. The app ships with none: everything here was downloaded.
/// The app and its widgets both read through here, from the app group they share, so a widget shows the same data as the app.
nonisolated enum CatalogueFiles {
	static let appGroup = "group.omeriadon.Pomology"

	/// The shared container, or the app's own folder when the app group isn't set up, so the app still works without widgets seeing updates.
	static let root: URL = {
		let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?.appending(path: "Library/Application Support")
			?? URL.applicationSupportDirectory
		let folder = base.appending(path: "Catalogue", directoryHint: .isDirectory)
		try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
		return folder
	}()

	/// Photos downloaded as they're shown. The system may clear them when space runs low, and they're fetched again when next shown.
	static let imageCache: URL = {
		let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?.appending(path: "Library/Caches")
			?? URL.cachesDirectory
		let folder = base.appending(path: "CatalogueImages", directoryHint: .isDirectory)
		try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
		return folder
	}()

	/// Photos someone chose to keep offline. Unlike the cache, the system leaves these alone.
	static let offlinePhotos: URL = {
		let folder = root.appending(path: "Photos", directoryHint: .isDirectory)
		try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
		return folder
	}()

	/// 3D models downloaded as they're viewed. The system may clear them when space runs low.
	static let modelCache: URL = {
		let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?.appending(path: "Library/Caches")
			?? URL.cachesDirectory
		let folder = base.appending(path: "CatalogueModels", directoryHint: .isDirectory)
		try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
		return folder
	}()

	/// 3D models someone chose to keep offline.
	static let offlineModels: URL = {
		let folder = root.appending(path: "Models", directoryHint: .isDirectory)
		try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
		return folder
	}()

	static var stateURL: URL { root.appending(path: "state.json") }
	static var selectionURL: URL { root.appending(path: "selection.json") }
	static var imageIndexURL: URL { root.appending(path: "images.json") }
	static var modelIndexURL: URL { root.appending(path: "models.json") }
	/// Downloaded data files, each in a folder named after its hash, so a new version never overwrites one in use.
	static var objects: URL { root.appending(path: "objects", directoryHint: .isDirectory) }

	static func objectURL(hash: String, name: String) -> URL {
		objects.appending(path: hash, directoryHint: .isDirectory).appending(path: name)
	}

	/// The app itself, also when a widget asks. Only badges and logos are in it.
	static let appBundle: Bundle = {
		var url = Bundle.main.bundleURL
		while url.pathExtension != "app", url.path != "/" {
			url.deleteLastPathComponent()
		}
		return url.pathExtension == "app" ? (Bundle(url: url) ?? .main) : .main
	}()

	// MARK: Choices

	/// What someone chose to download.
	struct Selection: Codable, Equatable, Sendable {
		/// Collections whose data is downloaded.
		var collections: Set<String> = []
		/// Collections whose photos are all downloaded and kept, instead of fetched as they're shown.
		var offlinePhotos: Set<String> = []

		/// Nothing chosen yet, so the app asks.
		var isEmpty: Bool { collections.isEmpty }
	}

	static func readSelection() -> Selection {
		guard let data = try? Data(contentsOf: selectionURL),
		      let selection = try? JSONDecoder().decode(Selection.self, from: data)
		else {
			return Selection()
		}
		return selection
	}

	static func writeSelection(_ selection: Selection) throws {
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.sortedKeys]
		try encoder.encode(selection).write(to: selectionURL, options: .atomic)
	}

	// MARK: What's here

	/// What the app last applied.
	struct State: Codable, Sendable {
		struct File: Codable, Hashable, Sendable {
			let name: String
			let hash: String
			let collection: String
			/// The folder it's in, such as `Devices`, for saying what changed.
			let kind: String
		}

		struct Changes: Codable, Equatable, Sendable {
			var added: [String: Int] = [:]
			var changed: [String: Int] = [:]
			var removed: [String: Int] = [:]
			/// Devices that are new to the catalogue, by name.
			var newDevices: [String] = []
			var files: Int = 0
			var bytes: Int = 0

			var isEmpty: Bool { added.isEmpty && changed.isEmpty && removed.isEmpty }
		}

		var manifest: RemoteCatalogue.Manifest?
		var manifestTag: String?
		var dataIndex: String?
		var imageIndex: String?
		var modelIndex: String?
		/// The collections the files below were downloaded for.
		var collections: Set<String> = []
		var files: [File] = []
		var checked: Date?
		var updated: Date?
		var changes: Changes?
	}

	static func readState() -> State? {
		guard let data = try? Data(contentsOf: stateURL) else { return nil }
		return try? JSONDecoder().decode(State.self, from: data)
	}

	static func writeState(_ state: State) throws {
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.sortedKeys]
		try encoder.encode(state).write(to: stateURL, options: .atomic)
	}

	/// The files a state points to, or nil when any is missing.
	static func resolve(_ files: [State.File]) -> [URL]? {
		var urls: [URL] = []
		urls.reserveCapacity(files.count)
		for file in files {
			let url = objectURL(hash: file.hash, name: file.name)
			guard FileManager.default.fileExists(atPath: url.path) else { return nil }
			urls.append(url)
		}
		return urls
	}

	/// The files to read the catalogue from. Empty until something has been downloaded.
	static func current() -> [URL] {
		guard let state = readState(), !state.files.isEmpty else { return [] }
		return resolve(state.files) ?? []
	}

	// MARK: Photos

	/// Every photo by asset name, and the commit their list is from.
	struct ImageIndex: Sendable {
		let commit: String
		let images: [String: RemoteCatalogue.ImageEntry]

		static let empty = ImageIndex(commit: "", images: [:])
	}

	private static let indexLock = NSLock()
	private nonisolated(unsafe) static var cachedIndex: (modified: Date, index: ImageIndex)?

	/// The photo list from the last download. Empty until the app has fetched it once.
	static func imageIndex() -> ImageIndex {
		let modified = (try? imageIndexURL.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
		return indexLock.withLock {
			if let cachedIndex, cachedIndex.modified == modified {
				return cachedIndex.index
			}
			guard let data = try? Data(contentsOf: imageIndexURL),
			      let decoded = try? JSONDecoder().decode(RemoteCatalogue.ImageIndex.self, from: data)
			else {
				return .empty
			}
			// A photo that isn't cleared isn't listed, so it's never downloaded, and a copy already here is never shown.
			let images = Dictionary(decoded.images.filter { Cleared.photo($0.asset) }.map { ($0.asset, $0) }) { first, _ in first }
			let index = ImageIndex(commit: decoded.commit, images: images)
			cachedIndex = (modified, index)
			return index
		}
	}

	/// Where a photo kept offline lives.
	static func offlineImageURL(for file: RemoteCatalogue.ImageFile) -> URL {
		offlinePhotos.appending(path: "\(file.hash).\(file.pathExtension)")
	}

	/// Where a photo is kept once downloaded as it's shown. The small copy has its own name.
	static func cachedImageURL(for file: RemoteCatalogue.ImageFile, small: Bool) -> URL {
		if small, let thumb = file.thumb {
			return imageCache.appending(path: "\(thumb).small.heic")
		}
		return imageCache.appending(path: "\(file.hash).\(file.pathExtension)")
	}

	/// A photo already on this device: the small copy first when that's what's asked for, as it's far quicker to decode,
	/// then one kept offline, then either size rather than nothing.
	/// Widgets use this, as they can't wait for a download.
	static func cachedImageURL(asset: String, dark: Bool, small: Bool) -> URL? {
		guard let entry = imageIndex().images[asset] else { return nil }
		let file = dark ? (entry.dark ?? entry.light) : entry.light
		if small, file.thumb != nil {
			let url = cachedImageURL(for: file, small: true)
			if FileManager.default.fileExists(atPath: url.path) {
				return url
			}
		}
		let offline = offlineImageURL(for: file)
		if FileManager.default.fileExists(atPath: offline.path) {
			return offline
		}
		for wantsSmall in [small, !small] {
			let url = cachedImageURL(for: file, small: wantsSmall)
			if FileManager.default.fileExists(atPath: url.path) {
				return url
			}
		}
		return nil
	}

	// MARK: 3D Models

	/// Every 3D model by asset name, and the commit their list is from.
	struct ModelIndex: Sendable {
		let commit: String
		let models: [String: RemoteCatalogue.ModelEntry]

		static let empty = ModelIndex(commit: "", models: [:])
	}

	private nonisolated(unsafe) static var cachedModelIndex: (modified: Date, index: ModelIndex)?

	/// The 3D model list from the last download. Empty until the app has fetched it once.
	static func modelIndex() -> ModelIndex {
		let modified = (try? modelIndexURL.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
		return indexLock.withLock {
			if let cachedModelIndex, cachedModelIndex.modified == modified {
				return cachedModelIndex.index
			}
			guard let data = try? Data(contentsOf: modelIndexURL),
			      let decoded = try? JSONDecoder().decode(RemoteCatalogue.ModelIndex.self, from: data)
			else {
				return .empty
			}
			let models = Dictionary(decoded.models.filter { Cleared.model($0.asset) }.map { ($0.asset, $0) }) { first, _ in first }
			let index = ModelIndex(commit: decoded.commit, models: models)
			cachedModelIndex = (modified, index)
			return index
		}
	}

	/// Where a 3D model kept offline lives.
	static func offlineModelURL(for model: RemoteCatalogue.ModelEntry) -> URL {
		offlineModels.appending(path: "\(model.hash).\(model.ext)")
	}

	/// Where a 3D model downloaded on demand is cached.
	static func cachedModelURL(for model: RemoteCatalogue.ModelEntry) -> URL {
		modelCache.appending(path: "\(model.hash).\(model.ext)")
	}

	/// How much each collection takes on this device: its data plus the photos and 3D models kept offline.
	static func usage(state: State?) -> [String: Int64] {
		var usage: [String: Int64] = [:]
		for file in state?.files ?? [] {
			let url = objectURL(hash: file.hash, name: file.name)
			let size = (try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey]).totalFileAllocatedSize) ?? 0
			usage[file.collection, default: 0] += Int64(size)
		}
		for entry in imageIndex().images.values {
			for file in entry.files {
				let url = offlineImageURL(for: file)
				if let size = try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey]).totalFileAllocatedSize {
					usage[entry.collection, default: 0] += Int64(size)
				}
			}
		}
		var seenModels: Set<String> = []
		for entry in modelIndex().models.values where seenModels.insert("\(entry.collection)/\(entry.hash)").inserted {
			let url = offlineModelURL(for: entry)
			if let size = try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey]).totalFileAllocatedSize {
				usage[entry.collection, default: 0] += Int64(size)
			}
		}
		return usage
	}
}
