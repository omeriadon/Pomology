import Foundation
import OSLog

/// The catalogue the app shows, readable from any thread. Siri, Spotlight and the screens all read it here.
final nonisolated class LiveCatalogue: @unchecked Sendable {
	static let shared = LiveCatalogue()

	private let lock = NSLock()
	private var value: Catalogue

	private init() {
		let files = CatalogueFiles.current()
		let contents = CatalogueContents(files: files)
		// A download this build can't read never gets applied, but if one ever slips through, the app's own copy is always safe.
		if contents.unreadable.isEmpty || files == CatalogueFiles.bundledFiles {
			value = Catalogue(contents: contents)
		} else {
			Logger(subsystem: "Pomology", category: "Catalogue").error("Downloaded data is unreadable, so the app's own copy is used")
			value = Catalogue(files: CatalogueFiles.bundledFiles)
		}
	}

	var catalogue: Catalogue {
		lock.withLock { value }
	}

	func replace(with catalogue: Catalogue) {
		lock.withLock { value = catalogue }
	}
}

/// How far a download has got.
nonisolated struct SyncProgress: Equatable, Sendable {
	enum Unit: Equatable, Sendable {
		/// Separate files, counted.
		case files
		/// One download of everything, counted in bytes.
		case bytes
	}

	var unit: Unit
	var completed: Int
	var total: Int

	var fraction: Double {
		total == 0 ? 0 : min(1, Double(completed) / Double(total))
	}
}

/// Fetches what changed on GitHub since the last check, and nothing else.
///
/// 1. The manifest is a few hundred bytes. When it hasn't changed, GitHub answers 304 and that's the whole check.
/// 2. The data index lists every file's git hash. The app hashes its own copy the same way, so only the difference is fetched.
/// 3. A few changes come as separate files, in parallel. Many come as one pack, as that's quicker than many requests.
/// 4. The new catalogue is read in full before it replaces the old one, so a file this build can't read never reaches a screen.
actor CatalogueSync {
	enum Outcome: Sendable {
		case upToDate(CatalogueFiles.State)
		case updated(Catalogue, CatalogueFiles.State)
	}

	static let shared = CatalogueSync()

	/// Above this many changed files, the pack is quicker than separate requests.
	private static let packThreshold = 40
	private static let parallelDownloads = 8

	private let session: URLSession
	private let logger = Logger(subsystem: "Pomology", category: "Sync")
	/// The app's own files by git hash. Worked out once per launch, as the app's copy can't change while it runs.
	private var bundledHashes: [String: String]?

	private init() {
		let configuration = URLSessionConfiguration.default
		// The app keeps its own copies by hash, so the URL cache would only hold everything twice.
		configuration.urlCache = nil
		configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
		configuration.timeoutIntervalForRequest = 20
		configuration.httpMaximumConnectionsPerHost = Self.parallelDownloads
		configuration.waitsForConnectivity = false
		session = URLSession(configuration: configuration)
	}

	/// Checks for new data and downloads it. `onDownload` is called only once there's something to fetch, so a quick check shows nothing.
	func run(force: Bool, onDownload: @escaping @Sendable (SyncProgress) -> Void) async throws -> Outcome {
		let fingerprint = CatalogueFiles.bundleFingerprint
		var previous = CatalogueFiles.readState()
		// A new build ships its own data, so what was downloaded for the old build is weighed again.
		if previous?.fingerprint != fingerprint {
			previous = nil
		}

		var request = URLRequest(url: RemoteCatalogue.manifestURL)
		if !force, let previous, previous.manifest != nil, let tag = previous.manifestTag {
			request.setValue(tag, forHTTPHeaderField: "If-None-Match")
		}
		let (manifestData, response) = try await session.data(for: request)
		let status = (response as? HTTPURLResponse)?.statusCode ?? 0
		if status == 304, var state = previous, CatalogueFiles.resolve(state.files) != nil {
			state.checked = .now
			try CatalogueFiles.writeState(state)
			return .upToDate(state)
		}
		guard status == 200 else {
			throw RemoteCatalogue.RemoteError.server(status)
		}
		let manifest = try JSONDecoder().decode(RemoteCatalogue.Manifest.self, from: manifestData)
		let tag = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "ETag")
		guard manifest.format <= RemoteCatalogue.format, manifest.schema <= RemoteCatalogue.schema else {
			if var state = previous {
				state.checked = .now
				try? CatalogueFiles.writeState(state)
			}
			throw RemoteCatalogue.RemoteError.newerSchema
		}

		// The photo list is small and needed before any photo can load, so it's kept current even when the data hasn't moved.
		let hasImageIndex = FileManager.default.fileExists(atPath: CatalogueFiles.imageIndexURL.path)
		if previous?.imageIndex != manifest.images.index || !hasImageIndex {
			let data = try await published(manifest.images.index)
			try data.write(to: CatalogueFiles.imageIndexURL, options: .atomic)
		}

		if var state = previous,
		   state.dataIndex == manifest.data.index,
		   CatalogueFiles.resolve(state.files) != nil
		{
			state.manifest = manifest
			state.manifestTag = tag
			state.imageIndex = manifest.images.index
			state.checked = .now
			try CatalogueFiles.writeState(state)
			return .upToDate(state)
		}

		let index = try JSONDecoder().decode(RemoteCatalogue.DataIndex.self, from: published(manifest.data.index))
		let bundled = bundledFilesByHash()
		let missing = index.files.filter { file in
			bundled[file.hash] == nil && !FileManager.default.fileExists(atPath: CatalogueFiles.objectURL(hash: file.hash, name: file.name).path)
		}
		let missingBytes = missing.reduce(0) { $0 + $1.size }

		if !missing.isEmpty {
			logger.info("Fetching \(missing.count) changed files, \(missingBytes) bytes")
			if missing.count > Self.packThreshold || missingBytes > manifest.data.packBytes {
				try await downloadPack(manifest.data, missing: missing, onDownload: onDownload)
			} else {
				try await download(missing, commit: index.commit, onDownload: onDownload)
			}
		}

		let files = index.files.map { file in
			CatalogueFiles.State.File(name: file.name, hash: file.hash, bundled: bundled[file.hash], kind: Self.kind(of: file.path))
		}
		guard let urls = CatalogueFiles.resolve(files) else {
			throw RemoteCatalogue.RemoteError.damaged
		}
		let contents = CatalogueContents(files: urls)
		guard contents.unreadable.isEmpty else {
			throw RemoteCatalogue.RemoteError.unreadable(contents.unreadable.map(\.file.lastPathComponent))
		}
		let catalogue = Catalogue(contents: contents)

		let oldFiles = previous?.files ?? bundledAsFiles(bundled)
		var changes = Self.changes(from: oldFiles, to: index.files, in: catalogue)
		changes.files = missing.count
		changes.bytes = missingBytes
		let state = CatalogueFiles.State(
			fingerprint: fingerprint,
			manifest: manifest,
			manifestTag: tag,
			dataIndex: manifest.data.index,
			imageIndex: manifest.images.index,
			files: files,
			checked: .now,
			updated: changes.isEmpty ? previous?.updated : .now,
			changes: changes.isEmpty ? previous?.changes : changes
		)
		try CatalogueFiles.writeState(state)
		removeUnused(keeping: files)
		return .updated(catalogue, state)
	}

	// MARK: Downloads

	/// A file the publish step made. Its name is its SHA-256, so a damaged download is caught here.
	private func published(_ path: String) async throws -> Data {
		let data = try await fetch(RemoteCatalogue.publishedURL(path))
		let expected = ((path as NSString).lastPathComponent as NSString).deletingPathExtension.split(separator: "-").last.map(String.init)
		guard RemoteCatalogue.sha256(data) == expected else {
			throw RemoteCatalogue.RemoteError.damaged
		}
		return data
	}

	/// One request, tried again once after a pause when GitHub is busy.
	private func fetch(_ url: URL) async throws -> Data {
		for attempt in 0 ..< 2 {
			let (data, response) = try await session.data(from: url)
			let status = (response as? HTTPURLResponse)?.statusCode ?? 0
			if status == 200 {
				return data
			}
			if attempt == 0, status == 429 || status >= 500 {
				try await Task.sleep(for: .seconds(2))
				continue
			}
			throw RemoteCatalogue.RemoteError.server(status)
		}
		throw RemoteCatalogue.RemoteError.damaged
	}

	private func download(_ files: [RemoteCatalogue.DataFile], commit: String, onDownload: @escaping @Sendable (SyncProgress) -> Void) async throws {
		var progress = SyncProgress(unit: .files, completed: 0, total: files.count)
		onDownload(progress)
		let session = session
		try await withThrowingTaskGroup(of: Void.self) { group in
			var pending = files[...]
			func startNext() {
				guard let file = pending.popFirst() else { return }
				group.addTask {
					let (data, response) = try await session.data(from: RemoteCatalogue.sourceURL(file.path, commit: commit))
					guard (response as? HTTPURLResponse)?.statusCode == 200 else {
						throw RemoteCatalogue.RemoteError.server((response as? HTTPURLResponse)?.statusCode ?? 0)
					}
					guard RemoteCatalogue.blobHash(data) == file.hash else {
						throw RemoteCatalogue.RemoteError.damaged
					}
					try Self.store(data, hash: file.hash, name: file.name)
				}
			}
			for _ in 0 ..< Self.parallelDownloads {
				startNext()
			}
			while try await group.next() != nil {
				progress.completed += 1
				onDownload(progress)
				startNext()
			}
		}
	}

	private func downloadPack(_ data: RemoteCatalogue.Manifest.DataFiles, missing: [RemoteCatalogue.DataFile], onDownload: @escaping @Sendable (SyncProgress) -> Void) async throws {
		var progress = SyncProgress(unit: .bytes, completed: 0, total: data.packBytes)
		onDownload(progress)
		let (bytes, response) = try await session.bytes(from: RemoteCatalogue.publishedURL(data.pack))
		guard (response as? HTTPURLResponse)?.statusCode == 200 else {
			throw RemoteCatalogue.RemoteError.server((response as? HTTPURLResponse)?.statusCode ?? 0)
		}
		var compressed = Data()
		compressed.reserveCapacity(data.packBytes)
		var buffer = [UInt8]()
		buffer.reserveCapacity(32 << 10)
		for try await byte in bytes {
			buffer.append(byte)
			if buffer.count == 32 << 10 {
				compressed.append(contentsOf: buffer)
				buffer.removeAll(keepingCapacity: true)
				progress.completed = compressed.count
				onDownload(progress)
			}
		}
		compressed.append(contentsOf: buffer)
		progress.completed = compressed.count
		onDownload(progress)

		let expected = ((data.pack as NSString).lastPathComponent as NSString).deletingPathExtension
		guard RemoteCatalogue.sha256(compressed) == expected else {
			throw RemoteCatalogue.RemoteError.damaged
		}
		let pack = try RemoteCatalogue.Pack(compressed: compressed)
		for file in missing {
			guard let entry = pack.files[file.hash], RemoteCatalogue.blobHash(entry.data) == file.hash else {
				throw RemoteCatalogue.RemoteError.damaged
			}
			try Self.store(entry.data, hash: file.hash, name: file.name)
		}
	}

	private nonisolated static func store(_ data: Data, hash: String, name: String) throws {
		let url = CatalogueFiles.objectURL(hash: hash, name: name)
		try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
		try data.write(to: url, options: .atomic)
	}

	// MARK: What's here

	/// The app's own data files by git hash, as paths inside the app.
	private func bundledFilesByHash() -> [String: String] {
		if let bundledHashes { return bundledHashes }
		let resources = CatalogueFiles.appBundle.resourceURL?.standardizedFileURL.path ?? ""
		var hashes: [String: String] = [:]
		for file in CatalogueFiles.bundledFiles {
			guard let data = try? Data(contentsOf: file) else { continue }
			let path = file.standardizedFileURL.path
			let relative = path.hasPrefix(resources) ? String(path.dropFirst(resources.count)).trimmingPrefix("/") : file.lastPathComponent
			hashes[RemoteCatalogue.blobHash(data)] = String(relative)
		}
		bundledHashes = hashes
		return hashes
	}

	/// The app's own copy, described the way a state lists files, for comparing the first download against.
	private func bundledAsFiles(_ bundled: [String: String]) -> [CatalogueFiles.State.File] {
		bundled.map { hash, path in
			CatalogueFiles.State.File(name: (path as NSString).lastPathComponent, hash: hash, bundled: path, kind: nil)
		}
	}

	/// Downloads no version uses any more.
	private func removeUnused(keeping files: [CatalogueFiles.State.File]) {
		let used = Set(files.filter { $0.bundled == nil }.map(\.hash))
		let folders = (try? FileManager.default.contentsOfDirectory(at: CatalogueFiles.objects, includingPropertiesForKeys: nil)) ?? []
		for folder in folders where !used.contains(folder.lastPathComponent) {
			try? FileManager.default.removeItem(at: folder)
		}
	}

	/// What changed, by kind of file, such as two new devices and one updated beta timeline.
	private static func changes(from old: [CatalogueFiles.State.File], to new: [RemoteCatalogue.DataFile], in catalogue: Catalogue) -> CatalogueFiles.State.Changes {
		let oldByName = Dictionary(old.map { ($0.name, $0.hash) }) { first, _ in first }
		let newNames = Set(new.map(\.name))
		var changes = CatalogueFiles.State.Changes()
		for file in new {
			let folder = kind(of: file.path)
			switch oldByName[file.name] {
				case nil:
					changes.added[folder, default: 0] += 1
					if folder == "Devices", let device = catalogue.device((file.name as NSString).deletingPathExtension) {
						changes.newDevices.append(device.name)
					}
				case file.hash:
					continue
				default:
					changes.changed[folder, default: 0] += 1
			}
		}
		for file in old where !newNames.contains(file.name) {
			changes.removed[file.kind ?? kind(of: file.bundled ?? ""), default: 0] += 1
		}
		return changes
	}

	/// The folder a data file sits in, such as `Devices` or `Betas`.
	static func kind(of path: String) -> String {
		let parts = path.split(separator: "/")
		if let data = parts.firstIndex(of: "Data"), data + 2 < parts.count {
			return String(parts[data + 1])
		}
		if parts.count >= 2 {
			return String(parts[parts.count - 2])
		}
		return "Other"
	}
}
