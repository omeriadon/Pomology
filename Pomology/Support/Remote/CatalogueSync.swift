import Foundation
import OSLog

/// The catalogue the app shows, readable from any thread. Siri, Spotlight and the screens all read it here.
final nonisolated class LiveCatalogue: @unchecked Sendable {
	static let shared = LiveCatalogue()

	private let lock = NSLock()
	private var value: Catalogue

	private init() {
		let contents = CatalogueContents(files: CatalogueFiles.current())
		if !contents.unreadable.isEmpty {
			// A download this build can't read is never applied, so this only happens if files were damaged on disk.
			Logger(subsystem: "Pomology", category: "Catalogue").error("\(contents.unreadable.count) downloaded files are unreadable and were left out")
		}
		value = Catalogue(contents: contents)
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
	enum Stage: Equatable, Sendable {
		/// Fetching files.
		case downloading
		/// Unpacking the pack into separate files.
		case extracting
		/// Reading the new data before it replaces the old.
		case checking
		/// Fetching photos to keep offline.
		case photos
		/// Fetching 3D models to keep offline.
		case models
	}

	enum Unit: Equatable, Sendable {
		/// Separate files, counted.
		case files
		/// One download, or photos, counted in bytes.
		case bytes
	}

	var stage: Stage = .downloading
	var unit: Unit
	var completed: Int
	var total: Int

	var fraction: Double {
		total == 0 ? 0 : min(1, Double(completed) / Double(total))
	}
}

/// Fetches what changed in the R2 bucket since the last check, for the collections someone chose, and nothing else.
///
/// 1. The manifest is a few kilobytes. When it hasn't changed, the bucket answers 304 and that's the whole check.
/// 2. The data index lists every file's git hash and collection, so only chosen files the device lacks are fetched.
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
	private var cachedDataIndex: (path: String, index: RemoteCatalogue.DataIndex)?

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

	/// Just the manifest, for showing what can be downloaded before anything is chosen.
	func manifest() async throws -> RemoteCatalogue.Manifest {
		let data = try await fetch(RemoteCatalogue.manifestURL)
		let manifest = try JSONDecoder().decode(RemoteCatalogue.Manifest.self, from: data)
		guard manifest.format <= RemoteCatalogue.format, manifest.schema <= RemoteCatalogue.schema else {
			throw RemoteCatalogue.RemoteError.newerSchema
		}
		return manifest
	}

	/// Checks for new data and downloads what the selection asks for. `onProgress` is called only once there's something to fetch, so a quick check shows nothing.
	func run(selection: CatalogueFiles.Selection, force: Bool, onProgress: @escaping @Sendable (SyncProgress) -> Void) async throws -> Outcome {
		let previous = CatalogueFiles.readState()

		var request = URLRequest(url: RemoteCatalogue.manifestURL)
		if !force, let previous, previous.manifest != nil, let tag = previous.manifestTag {
			request.setValue(tag, forHTTPHeaderField: "If-None-Match")
		}
		let (manifestData, response) = try await session.data(for: request)
		let status = (response as? HTTPURLResponse)?.statusCode ?? 0
		let wanted = Self.wanted(selection, in: previous?.manifest)
		if status == 304, var state = previous, state.collections == wanted, CatalogueFiles.resolve(state.files) != nil {
			state.checked = .now
			try CatalogueFiles.writeState(state)
			return .upToDate(state)
		}
		let manifest: RemoteCatalogue.Manifest
		let tag: String?
		if status == 304, let known = previous?.manifest {
			// Only the selection changed, so the manifest on disk still holds.
			manifest = known
			tag = previous?.manifestTag
		} else {
			guard status == 200 else {
				throw RemoteCatalogue.RemoteError.server(status)
			}
			manifest = try JSONDecoder().decode(RemoteCatalogue.Manifest.self, from: manifestData)
			tag = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "ETag")
		}
		guard manifest.format <= RemoteCatalogue.format, manifest.schema <= RemoteCatalogue.schema else {
			if var state = previous {
				state.checked = .now
				try? CatalogueFiles.writeState(state)
			}
			throw RemoteCatalogue.RemoteError.newerSchema
		}
		let collections = Self.wanted(selection, in: manifest)

		// The photo list is small and needed before any photo can load, so it's kept current even when the data hasn't moved.
		let hasImageIndex = FileManager.default.fileExists(atPath: CatalogueFiles.imageIndexURL.path)
		if previous?.imageIndex != manifest.images.index || !hasImageIndex {
			let data = try await published(manifest.images.index)
			try data.write(to: CatalogueFiles.imageIndexURL, options: .atomic)
		}
		if let models = manifest.models {
			let hasModelIndex = FileManager.default.fileExists(atPath: CatalogueFiles.modelIndexURL.path)
			if previous?.modelIndex != models.index || !hasModelIndex {
				let data = try await published(models.index)
				try data.write(to: CatalogueFiles.modelIndexURL, options: .atomic)
			}
		}

		if var state = previous,
		   state.dataIndex == manifest.data.index,
		   state.collections == collections,
		   CatalogueFiles.resolve(state.files) != nil
		{
			state.manifest = manifest
			state.manifestTag = tag
			state.imageIndex = manifest.images.index
			state.modelIndex = manifest.models?.index
			state.checked = .now
			try CatalogueFiles.writeState(state)
			return .upToDate(state)
		}

		let indexData = try await published(manifest.data.index)
		let index = try JSONDecoder().decode(RemoteCatalogue.DataIndex.self, from: indexData)
		let chosen = index.files.filter { collections.contains($0.collection) }
		let missing = chosen.filter { file in
			!FileManager.default.fileExists(atPath: CatalogueFiles.objectURL(hash: file.hash, name: file.name).path)
		}
		let missingBytes = missing.reduce(0) { $0 + $1.size }

		if !missing.isEmpty {
			logger.info("Fetching \(missing.count) files, \(missingBytes) bytes")
			if missing.count > Self.packThreshold || missingBytes > manifest.data.packBytes {
				try await downloadPack(manifest.data, missing: missing, onProgress: onProgress)
			} else {
				try await download(missing, onProgress: onProgress)
			}
		}

		let files = chosen.map { file in
			CatalogueFiles.State.File(name: file.name, hash: file.hash, collection: file.collection, kind: Self.kind(of: file.path))
		}
		// If the data files themselves didn't change (e.g. toggling a models-only collection), skip re-decoding the whole catalogue.
		if var state = previous,
		   state.files == files,
		   CatalogueFiles.resolve(files) != nil
		{
			state.manifest = manifest
			state.manifestTag = tag
			state.dataIndex = manifest.data.index
			state.imageIndex = manifest.images.index
			state.modelIndex = manifest.models?.index
			state.collections = collections
			state.checked = .now
			try CatalogueFiles.writeState(state)
			return .upToDate(state)
		}

		onProgress(SyncProgress(stage: .checking, unit: .files, completed: 0, total: chosen.count))
		guard let urls = CatalogueFiles.resolve(files) else {
			throw RemoteCatalogue.RemoteError.damaged
		}
		let contents = CatalogueContents(files: urls)
		guard contents.unreadable.isEmpty else {
			throw RemoteCatalogue.RemoteError.unreadable(contents.unreadable.map(\.file.lastPathComponent))
		}
		let catalogue = Catalogue(contents: contents)

		// Only collections chosen before and now count as changed, so adding iPhone doesn't read as 50 new devices.
		let kept = collections.intersection(previous?.collections ?? [])
		var changes = Self.changes(
			from: (previous?.files ?? []).filter { kept.contains($0.collection) },
			to: chosen.filter { kept.contains($0.collection) },
			in: catalogue
		)
		changes.files = missing.count
		changes.bytes = missingBytes
		let state = CatalogueFiles.State(
			manifest: manifest,
			manifestTag: tag,
			dataIndex: manifest.data.index,
			imageIndex: manifest.images.index,
			modelIndex: manifest.models?.index,
			collections: collections,
			files: files,
			checked: .now,
			updated: changes.isEmpty ? previous?.updated : .now,
			changes: changes.isEmpty ? previous?.changes : changes
		)
		try CatalogueFiles.writeState(state)
		removeUnused(keeping: files)
		return .updated(catalogue, state)
	}

	/// Fetches JSON files for `collections` on demand so any screen works online even if not downloaded for offline use.
	func fetchOnline(
		collections requested: Set<String>,
		existingFiles: [CatalogueFiles.State.File]
	) async throws -> (catalogue: Catalogue, files: [CatalogueFiles.State.File], manifest: RemoteCatalogue.Manifest) {
		let manifest = try await manifest()
		let hasImageIndex = FileManager.default.fileExists(atPath: CatalogueFiles.imageIndexURL.path)
		if !hasImageIndex {
			let data = try await published(manifest.images.index)
			try data.write(to: CatalogueFiles.imageIndexURL, options: .atomic)
		}
		if let models = manifest.models, !FileManager.default.fileExists(atPath: CatalogueFiles.modelIndexURL.path) {
			let data = try await published(models.index)
			try data.write(to: CatalogueFiles.modelIndexURL, options: .atomic)
		}

		let listed = Set(manifest.collections.map(\.id))
		let required = Self.requiredIDs(in: manifest)
		let wanted = requested.intersection(listed).union(required)

		let index: RemoteCatalogue.DataIndex
		if let cached = cachedDataIndex, cached.path == manifest.data.index {
			index = cached.index
		} else {
			let indexData = try await published(manifest.data.index)
			let decoded = try JSONDecoder().decode(RemoteCatalogue.DataIndex.self, from: indexData)
			cachedDataIndex = (manifest.data.index, decoded)
			index = decoded
		}

		let chosen = index.files.filter { wanted.contains($0.collection) }
		let missing = chosen.filter { file in
			!FileManager.default.fileExists(atPath: CatalogueFiles.objectURL(hash: file.hash, name: file.name).path)
		}
		if !missing.isEmpty {
			let missingBytes = missing.reduce(0) { $0 + $1.size }
			if missing.count > Self.packThreshold || missingBytes > manifest.data.packBytes {
				try await downloadPack(manifest.data, missing: missing) { _ in }
			} else {
				try await download(missing) { _ in }
			}
		}

		let fetchedFiles = chosen.map { file in
			CatalogueFiles.State.File(name: file.name, hash: file.hash, collection: file.collection, kind: Self.kind(of: file.path))
		}
		var byKey: [String: CatalogueFiles.State.File] = [:]
		for file in existingFiles {
			byKey["\(file.kind)/\(file.name)"] = file
		}
		for file in fetchedFiles {
			byKey["\(file.kind)/\(file.name)"] = file
		}
		let merged = Array(byKey.values)
		guard let urls = CatalogueFiles.resolve(merged) else {
			throw RemoteCatalogue.RemoteError.damaged
		}
		let contents = CatalogueContents(files: urls)
		return (Catalogue(contents: contents), fetchedFiles, manifest)
	}

	/// Collections always downloaded alongside any choice, never listed in Downloads.
	nonisolated static func requiredIDs(in manifest: RemoteCatalogue.Manifest) -> Set<String> {
		var ids = Set(manifest.collections.filter(\.required).map(\.id))
		for id in ["glossary", "leadership", "events", "services"] where manifest.collections.contains(where: { $0.id == id }) {
			ids.insert(id)
		}
		return ids
	}

	/// The collections to download: the chosen ones the manifest still lists, plus the ones everything needs.
	private static func wanted(_ selection: CatalogueFiles.Selection, in manifest: RemoteCatalogue.Manifest?) -> Set<String> {
		guard !selection.isEmpty else { return [] }
		guard let manifest else { return selection.collections }
		let listed = Set(manifest.collections.map(\.id))
		let required = Self.requiredIDs(in: manifest)
		return selection.collections.intersection(listed).union(required)
	}

	// MARK: Photos kept offline

	/// Downloads every photo of the collections kept offline, and removes the ones no longer kept.
	func syncOfflinePhotos(_ selection: CatalogueFiles.Selection, required: Set<String> = [], onProgress: @escaping @Sendable (SyncProgress) -> Void) async throws {
		let index = CatalogueFiles.imageIndex()
		let kept = selection.isEmpty ? [] : selection.offlinePhotos.intersection(selection.collections).union(required)
		let files = index.images.values
			.filter { kept.contains($0.collection) }
			.flatMap(\.files)
		let keptNames = Set(files.map { CatalogueFiles.offlineImageURL(for: $0).lastPathComponent })
		let present = Set((try? FileManager.default.contentsOfDirectory(atPath: CatalogueFiles.offlinePhotos.path)) ?? [])
		for name in present.subtracting(keptNames) {
			try? FileManager.default.removeItem(at: CatalogueFiles.offlinePhotos.appending(path: name))
		}
		let missing = files.filter { !present.contains(CatalogueFiles.offlineImageURL(for: $0).lastPathComponent) }
		guard !missing.isEmpty else { return }

		var progress = SyncProgress(stage: .photos, unit: .bytes, completed: 0, total: missing.reduce(0) { $0 + $1.size })
		onProgress(progress)
		let session = session
		try await withThrowingTaskGroup(of: Int.self) { group in
			var pending = missing[...]
			func startNext() {
				guard let file = pending.popFirst() else { return }
				group.addTask {
					let (temporary, response) = try await session.download(from: RemoteCatalogue.objectURL(file.hash))
					guard (response as? HTTPURLResponse)?.statusCode == 200 else {
						throw RemoteCatalogue.RemoteError.server((response as? HTTPURLResponse)?.statusCode ?? 0)
					}
					let data = try Data(contentsOf: temporary, options: .mappedIfSafe)
					guard RemoteCatalogue.blobHash(data) == file.hash else {
						throw RemoteCatalogue.RemoteError.damaged
					}
					let destination = CatalogueFiles.offlineImageURL(for: file)
					try? FileManager.default.removeItem(at: destination)
					try FileManager.default.moveItem(at: temporary, to: destination)
					return file.size
				}
			}
			for _ in 0 ..< 6 {
				startNext()
			}
			while let size = try await group.next() {
				progress.completed += size
				onProgress(progress)
				startNext()
			}
		}
	}

	// MARK: 3D models kept offline

	/// Downloads every 3D model of the chosen collections, and removes the ones no longer kept.
	func syncOfflineModels(_ selection: CatalogueFiles.Selection, onProgress: @escaping @Sendable (SyncProgress) -> Void) async throws {
		let index = CatalogueFiles.modelIndex()
		let files = index.models.values.filter { selection.collections.contains($0.collection) }
		let keptNames = Set(files.map { CatalogueFiles.offlineModelURL(for: $0).lastPathComponent })
		let present = Set((try? FileManager.default.contentsOfDirectory(atPath: CatalogueFiles.offlineModels.path)) ?? [])
		for name in present.subtracting(keptNames) {
			try? FileManager.default.removeItem(at: CatalogueFiles.offlineModels.appending(path: name))
		}
		var seen: Set<String> = []
		let missing = files.filter { file in
			let name = CatalogueFiles.offlineModelURL(for: file).lastPathComponent
			return !present.contains(name) && seen.insert(name).inserted
		}
		guard !missing.isEmpty else { return }

		var progress = SyncProgress(stage: .models, unit: .bytes, completed: 0, total: missing.reduce(0) { $0 + $1.size })
		onProgress(progress)
		let session = session
		try await withThrowingTaskGroup(of: Int.self) { group in
			var pending = missing[...]
			func startNext() {
				guard let file = pending.popFirst() else { return }
				group.addTask {
					let (temporary, response) = try await session.download(from: RemoteCatalogue.objectURL(file.hash))
					guard (response as? HTTPURLResponse)?.statusCode == 200 else {
						throw RemoteCatalogue.RemoteError.server((response as? HTTPURLResponse)?.statusCode ?? 0)
					}
					let data = try Data(contentsOf: temporary, options: .mappedIfSafe)
					guard RemoteCatalogue.blobHash(data) == file.hash else {
						throw RemoteCatalogue.RemoteError.damaged
					}
					let destination = CatalogueFiles.offlineModelURL(for: file)
					try? FileManager.default.removeItem(at: destination)
					try FileManager.default.moveItem(at: temporary, to: destination)
					return file.size
				}
			}
			for _ in 0 ..< 4 {
				startNext()
			}
			while let size = try await group.next() {
				progress.completed += size
				onProgress(progress)
				startNext()
			}
		}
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

	/// One request, tried again once after a pause when the server is busy.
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

	private func download(_ files: [RemoteCatalogue.DataFile], onProgress: @escaping @Sendable (SyncProgress) -> Void) async throws {
		var progress = SyncProgress(unit: .files, completed: 0, total: files.count)
		onProgress(progress)
		let session = session
		try await withThrowingTaskGroup(of: Void.self) { group in
			var pending = files[...]
			func startNext() {
				guard let file = pending.popFirst() else { return }
				group.addTask {
					let (data, response) = try await session.data(from: RemoteCatalogue.objectURL(file.hash))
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
				onProgress(progress)
				startNext()
			}
		}
	}

	private func downloadPack(_ data: RemoteCatalogue.Manifest.DataFiles, missing: [RemoteCatalogue.DataFile], onProgress: @escaping @Sendable (SyncProgress) -> Void) async throws {
		var progress = SyncProgress(unit: .bytes, completed: 0, total: data.packBytes)
		onProgress(progress)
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
				onProgress(progress)
			}
		}
		compressed.append(contentsOf: buffer)
		progress.completed = compressed.count
		onProgress(progress)

		let expected = ((data.pack as NSString).lastPathComponent as NSString).deletingPathExtension
		guard RemoteCatalogue.sha256(compressed) == expected else {
			throw RemoteCatalogue.RemoteError.damaged
		}
		var extracting = SyncProgress(stage: .extracting, unit: .files, completed: 0, total: missing.count)
		onProgress(extracting)
		let pack = try RemoteCatalogue.Pack(compressed: compressed)
		for file in missing {
			guard let entry = pack.files[file.hash], RemoteCatalogue.blobHash(entry.data) == file.hash else {
				throw RemoteCatalogue.RemoteError.damaged
			}
			try Self.store(entry.data, hash: file.hash, name: file.name)
			extracting.completed += 1
			if extracting.completed % 25 == 0 || extracting.completed == missing.count {
				onProgress(extracting)
			}
		}
	}

	private nonisolated static func store(_ data: Data, hash: String, name: String) throws {
		let url = CatalogueFiles.objectURL(hash: hash, name: name)
		try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
		try data.write(to: url, options: .atomic)
	}

	// MARK: Tidying

	/// Downloads no chosen collection uses any more.
	private func removeUnused(keeping files: [CatalogueFiles.State.File]) {
		let used = Set(files.map(\.hash))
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
			changes.removed[file.kind, default: 0] += 1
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
