import Foundation

/// Where the catalogue's files are on this device: the copy that ships in the app, plus whatever has been downloaded since.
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

	/// Downloaded photos. The system may clear them when space runs low, and they're fetched again when next shown.
	static let imageCache: URL = {
		let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?.appending(path: "Library/Caches")
			?? URL.cachesDirectory
		let folder = base.appending(path: "CatalogueImages", directoryHint: .isDirectory)
		try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
		return folder
	}()

	static var stateURL: URL { root.appending(path: "state.json") }
	static var imageIndexURL: URL { root.appending(path: "images.json") }
	/// Downloaded data files, each in a folder named after its hash, so a new version never overwrites one in use.
	static var objects: URL { root.appending(path: "objects", directoryHint: .isDirectory) }

	static func objectURL(hash: String, name: String) -> URL {
		objects.appending(path: hash, directoryHint: .isDirectory).appending(path: name)
	}

	/// The app itself, also when a widget asks.
	static let appBundle: Bundle = {
		var url = Bundle.main.bundleURL
		while url.pathExtension != "app", url.path != "/" {
			url.deleteLastPathComponent()
		}
		return url.pathExtension == "app" ? (Bundle(url: url) ?? .main) : .main
	}()

	/// The data that ships in the app.
	static let bundledFiles: [URL] = {
		guard let resources = appBundle.resourceURL,
		      let files = FileManager.default.enumerator(at: resources, includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey])
		else {
			return []
		}
		return files
			.compactMap { $0 as? URL }
			.filter { $0.pathExtension == "json" }
			.sorted { $0.path < $1.path }
	}()

	/// Changes whenever a new build of the app ships different data, so downloads made for an older build are checked again.
	static let bundleFingerprint: String = {
		let info = appBundle.infoDictionary ?? [:]
		var text = "\(info["CFBundleShortVersionString"] ?? "")-\(info["CFBundleVersion"] ?? "")"
		for file in bundledFiles {
			let values = try? file.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
			text += "|\(file.lastPathComponent):\(values?.fileSize ?? 0):\(values?.contentModificationDate?.timeIntervalSince1970 ?? 0)"
		}
		return RemoteCatalogue.sha256(Data(text.utf8))
	}()

	/// What the app last applied.
	struct State: Codable, Sendable {
		struct File: Codable, Hashable, Sendable {
			let name: String
			let hash: String
			/// The file's path inside the app, when the app's own copy is the right one. Otherwise it's a download.
			let bundled: String?
			/// The folder it's published in, such as `Devices`, for describing what changed.
			let kind: String?
		}

		/// What the last update changed, for the updates screen.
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

		var fingerprint: String
		var manifest: RemoteCatalogue.Manifest?
		var manifestTag: String?
		var dataIndex: String?
		var imageIndex: String?
		var files: [File]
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
		guard let resources = appBundle.resourceURL else { return nil }
		var urls: [URL] = []
		urls.reserveCapacity(files.count)
		for file in files {
			let url = if let bundled = file.bundled {
				resources.appending(path: bundled)
			} else {
				objectURL(hash: file.hash, name: file.name)
			}
			guard FileManager.default.fileExists(atPath: url.path) else { return nil }
			urls.append(url)
		}
		return urls
	}

	/// Debug builds read the data in the build, so edits to it show up instead of GitHub's copy, unless this is switched on in the catalogue sheet.
	/// Photos download either way.
	static let remoteDataInDebugKey = "usesRemoteDataInDebug"

	static var usesRemoteData: Bool {
		#if DEBUG
			UserDefaults(suiteName: appGroup)?.bool(forKey: remoteDataInDebugKey) ?? false
		#else
			true
		#endif
	}

	/// The files to read the catalogue from: the latest download when it suits this build, otherwise the app's own copy.
	static func current() -> [URL] {
		if usesRemoteData,
		   let state = readState(),
		   state.fingerprint == bundleFingerprint,
		   !state.files.isEmpty,
		   let urls = resolve(state.files)
		{
			return urls
		}
		return bundledFiles
	}

	// MARK: Photos

	/// Every photo by asset name, and the commit their paths are from.
	struct ImageIndex: Sendable {
		let commit: String
		let images: [String: RemoteCatalogue.ImageEntry]

		static let empty = ImageIndex(commit: "main", images: [:])
	}

	private static let indexLock = NSLock()
	nonisolated(unsafe) private static var cachedIndex: (modified: Date, index: ImageIndex)?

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
			let images = Dictionary(decoded.images.map { ($0.asset, $0) }) { first, _ in first }
			let index = ImageIndex(commit: decoded.commit, images: images)
			cachedIndex = (modified, index)
			return index
		}
	}

	/// Where a photo is kept once downloaded. The small copy has its own name.
	static func cachedImageURL(for file: RemoteCatalogue.ImageFile, small: Bool) -> URL {
		if small, let thumb = file.thumb {
			return imageCache.appending(path: "\(thumb).small.heic")
		}
		return imageCache.appending(path: "\(file.hash).\(file.pathExtension)")
	}

	/// A photo already on this device, preferring the size asked for but taking the other one rather than nothing.
	/// Widgets use this, as they can't wait for a download.
	static func cachedImageURL(asset: String, dark: Bool, small: Bool) -> URL? {
		guard let entry = imageIndex().images[asset] else { return nil }
		let file = dark ? (entry.dark ?? entry.light) : entry.light
		for wantsSmall in [small, !small] {
			let url = cachedImageURL(for: file, small: wantsSmall)
			if FileManager.default.fileExists(atPath: url.path) {
				return url
			}
		}
		return nil
	}
}
