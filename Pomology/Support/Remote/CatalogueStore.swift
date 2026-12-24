import Foundation
import Observation
import OSLog
import WidgetKit
#if os(iOS)
	import BackgroundTasks
#endif

/// Keeps the downloaded catalogue current, and holds what someone chose to download.
/// Routine checks are silent. A download someone asked for shows its progress, and a failure other than being offline is said.
@Observable final class CatalogueStore {
	enum Phase: Equatable {
		case idle
		/// Asking the server whether anything changed. Never shown.
		case checking
		/// Downloading, extracting or checking data, or fetching photos to keep offline.
		case working(SyncProgress)
		/// Done, with what changed. Nothing changed when it's empty.
		case finished(CatalogueFiles.State.Changes)
		case failed(String)
		/// The server has data this version can't read.
		case needsNewerApp
	}

	static let shared = CatalogueStore()
	static let refreshTaskID = "omeriadon.Pomology.catalogue-refresh"

	/// The catalogue every screen reads.
	private(set) var catalogue: Catalogue
	private(set) var phase = Phase.idle {
		didSet {
			if isBusy != phase.isBusy { isBusy = phase.isBusy }
		}
	}

	/// Stored rather than worked out from `phase`, so a view that only needs this isn't redrawn at every step of a download.
	private(set) var isBusy = false
	/// What the last check found, kept between launches.
	private(set) var state: CatalogueFiles.State?
	/// What someone chose to download.
	private(set) var selection: CatalogueFiles.Selection
	/// What can be downloaded, with sizes. Nil until the server has been asked once.
	private(set) var manifest: RemoteCatalogue.Manifest?
	/// Whether the download chooser is up. It opens when nothing is chosen, and stays open until the first download is done.
	var showsChooser = false
	/// Whether the Downloads management sheet is up (opened from Settings or the update banner).
	var showsDownloads = false
	/// Whether someone asked for the work under way, so its progress and result are worth showing.
	private(set) var isRequested = false
	/// How much each collection takes on this device.
	private(set) var usage: [String: Int64] = [:]
	/// Photos downloaded as they were shown, which the system may clear.
	private(set) var cacheBytes: Int64 = 0
	/// Why the last check failed, kept for the sheets after the banner goes.
	private(set) var lastError: String?
	/// The server has data this version can't read, so updates wait for a new version of the app.
	private(set) var needsNewerApp = false
	/// The chooser couldn't reach the server to list what's available.
	private(set) var isOffline = false

	/// Collections fetched on demand online during this session (not kept offline).
	private(set) var onlineCollections: Set<String> = []
	/// Collections currently being fetched on demand online.
	private(set) var loadingCollections: Set<String> = []
	/// Collections whose last on-demand online fetch failed (typically because the device is offline).
	private(set) var failedOnlineCollections: Set<String> = []

	private var onlineFiles: [CatalogueFiles.State.File] = []
	private var showsFailure = false
	private var hasShownNewerApp = false
	private var running: Task<Void, Never>?
	private var lastProgressUpdate = ContinuousClock.Instant.now - .seconds(1)
	/// What was chosen before the download someone asked for, put back if they cancel it.
	private var selectionBeforeRequest: CatalogueFiles.Selection?
	private let logger = Logger(subsystem: "Pomology", category: "Sync")

	private init() {
		catalogue = LiveCatalogue.shared.catalogue
		state = CatalogueFiles.readState()
		selection = CatalogueFiles.readSelection()
		manifest = state?.manifest
	}

	/// Nothing is chosen, so there's nothing to show yet.
	var needsChoice: Bool { selection.isEmpty }

	/// Whether `collectionID` is available right now (either downloaded offline or fetched online this session).
	func hasLoaded(_ collectionID: String) -> Bool {
		(state?.collections.contains(collectionID) == true) || onlineCollections.contains(collectionID)
	}

	func hasLoaded(allOf ids: Set<String>) -> Bool {
		expanded(ids).allSatisfy { hasLoaded($0) }
	}

	func isLoading(anyOf ids: Set<String>) -> Bool {
		!loadingCollections.isDisjoint(with: expanded(ids))
	}

	/// Ensures the requested collections are loaded in `catalogue`, fetching them on demand from R2 if online.
	func ensureAvailable(_ ids: Set<String>) async {
		let expanded = expanded(ids)
		let missing = expanded.filter { !hasLoaded($0) && !loadingCollections.contains($0) }
		guard !missing.isEmpty else { return }
		loadingCollections.formUnion(missing)
		failedOnlineCollections.subtract(missing)
		defer { loadingCollections.subtract(missing) }

		let existing = (state?.files ?? []) + onlineFiles
		do {
			let result = try await CatalogueSync.shared.fetchOnline(collections: missing, existingFiles: existing)
			manifest = result.manifest
			var byKey: [String: CatalogueFiles.State.File] = [:]
			for file in onlineFiles {
				byKey["\(file.kind)/\(file.name)"] = file
			}
			for file in result.files {
				byKey["\(file.kind)/\(file.name)"] = file
			}
			onlineFiles = Array(byKey.values)
			onlineCollections.formUnion(missing)
			isOffline = false
			apply(result.catalogue)
		} catch {
			isOffline = Self.isOffline(error)
			failedOnlineCollections.formUnion(missing)
		}
	}

	/// Reads the downloaded files again, as the region's prices and dates are picked while they're read.
	func reloadForRegion() async {
		let files = (state?.files ?? []) + onlineFiles
		guard let urls = CatalogueFiles.resolve(files) else { return }
		let reloaded = await Task.detached(priority: .userInitiated) {
			Catalogue(contents: CatalogueContents(files: urls))
		}.value
		apply(reloaded)
	}

	/// Expands merged collection IDs (e.g. `devices` -> `accessories`, `components`, `bands`) when the manifest still lists them separately.
	private func expanded(_ ids: Set<String>) -> Set<String> {
		let listed = manifest.map { Set($0.collections.map(\.id)) }
		var result = ids
		for id in ids {
			if let extras = CatalogueGroup.linkedIDs[id] {
				for extra in extras where listed?.contains(extra) ?? true {
					result.insert(extra)
				}
			}
		}
		if let listed {
			result.formIntersection(listed)
		}
		return result.isEmpty ? ids : result
	}

	/// The collections someone can pick, in the order the server lists them.
	var collections: [RemoteCatalogue.Collection] {
		guard let manifest else { return [] }
		let required = CatalogueSync.requiredIDs(in: manifest)
		return manifest.collections.filter { !required.contains($0.id) && Cleared.collection($0.id) }
	}

	/// The grouped rows shown in Downloads and the first-launch chooser.
	var downloadGroups: [CatalogueGroup] {
		CatalogueGroup.groups(of: collections)
	}

	var downloadItems: [CatalogueDownloadItem] {
		downloadGroups.flatMap(\.items)
	}

	/// Whether something is downloading outside the chooser, which shows its own progress. Its progress sits at the top of the screen.
	var isDownloading: Bool {
		guard !showsChooser, case .working = phase else { return false }
		return true
	}

	/// Whether the update banner is up: only for a download that's finished, or a failure worth saying.
	var showsBanner: Bool {
		switch phase {
			case .idle, .checking, .working: false
			case .finished: isRequested && !showsChooser
			case .failed: showsFailure && !showsChooser
			case .needsNewerApp: true
		}
	}

	var lastUpdated: Date? { state?.updated }
	/// The commit the data comes from, shortened as GitHub shows it.
	var commit: String? { state?.manifest.map { String($0.commit.prefix(7)) } }

	// MARK: Starting

	/// At launch: asks what to download when nothing is chosen, otherwise updates quietly.
	func start() {
		if needsChoice {
			showsChooser = true
			Task { await loadManifest() }
		} else {
			refresh()
		}
		updateUsage()
	}

	/// Fetches the list of what can be downloaded, for the chooser.
	func loadManifest() async {
		do {
			manifest = try await CatalogueSync.shared.manifest()
			isOffline = false
		} catch RemoteCatalogue.RemoteError.newerSchema {
			needsNewerApp = true
		} catch {
			isOffline = Self.isOffline(error)
			if !isOffline {
				lastError = Self.message(for: error)
			}
		}
	}

	// MARK: Choosing

	/// Saves what someone chose and downloads it, showing progress.
	func choose(_ selection: CatalogueFiles.Selection) {
		var normalized = selection
		normalized.offlinePhotos = normalized.collections
		if !isRequested {
			selectionBeforeRequest = self.selection
		}
		self.selection = normalized
		try? CatalogueFiles.writeSelection(normalized)
		if running != nil {
			running?.cancel()
			running = nil
		}
		refresh(requested: true)
	}

	/// Adds or removes a download item's data and photos.
	func setDownloaded(_ downloaded: Bool, for item: CatalogueDownloadItem) {
		var selection = selection
		if downloaded {
			selection.collections.formUnion(item.collectionIDs)
			selection.offlinePhotos.formUnion(item.collectionIDs)
		} else {
			selection.collections.subtract(item.collectionIDs)
			selection.offlinePhotos.subtract(item.collectionIDs)
			onlineCollections.subtract(item.collectionIDs)
			onlineFiles.removeAll { item.collectionIDs.contains($0.collection) }
		}
		choose(selection)
		if selection.isEmpty {
			showsChooser = true
		}
	}

	// MARK: Checking

	/// Checks when the last check was longer ago than `interval`.
	func refreshIfStale(after interval: TimeInterval) {
		if let checked = state?.checked, Date.now.timeIntervalSince(checked) < interval {
			return
		}
		refresh()
	}

	/// Checks the server now. A check someone asked for shows its progress and skips the shortcut for an unchanged manifest.
	func refresh(requested: Bool = false) {
		if requested {
			isRequested = true
		}
		guard running == nil else { return }
		let taskID = UUID()
		activeTaskID = taskID
		running = Task {
			await run(force: requested, taskID: taskID)
			if activeTaskID == taskID {
				running = nil
			}
		}
	}

	private var activeTaskID = UUID()

	/// Runs a check and waits for it to finish. Used by background refresh and pull-to-refresh.
	func refreshAndWait(requested: Bool = false) async {
		refresh(requested: requested)
		await running?.value
	}

	private func run(force: Bool, taskID: UUID) async {
		var force = force
		var used: CatalogueFiles.Selection
		repeat {
			used = selection
			guard !used.isEmpty else {
				if activeTaskID == taskID {
					phase = .idle
					isRequested = false
				}
				return
			}
			phase = .checking
			do {
				let outcome = try await CatalogueSync.shared.run(selection: used, force: force) { progress in
					Task { @MainActor in
						CatalogueStore.shared.show(progress)
					}
				}
				try Task.checkCancellation()
				var changes = CatalogueFiles.State.Changes()
				switch outcome {
					case let .upToDate(state):
						self.state = state
					case let .updated(catalogue, state):
						if state.dataIndex != self.state?.dataIndex {
							changes = state.changes ?? changes
						}
						self.state = state
						// Re-apply any collections already loaded online this session so navigating tabs stays seamless.
						let extras = onlineFiles.filter { !state.collections.contains($0.collection) }
						if !extras.isEmpty, let urls = CatalogueFiles.resolve(state.files + extras) {
							let merged = await Task.detached(priority: .userInitiated) {
								Catalogue(contents: CatalogueContents(files: urls))
							}.value
							try Task.checkCancellation()
							apply(merged)
						} else {
							apply(catalogue)
						}
				}
				manifest = state?.manifest ?? manifest
				let required = manifest.map(CatalogueSync.requiredIDs(in:)) ?? []
				try await CatalogueSync.shared.syncOfflinePhotos(used, required: required) { progress in
					Task { @MainActor in
						CatalogueStore.shared.show(progress)
					}
				}
				try await CatalogueSync.shared.syncOfflineModels(used) { progress in
					Task { @MainActor in
						CatalogueStore.shared.show(progress)
					}
				}
				lastError = nil
				needsNewerApp = false
				isOffline = false
				if selection == used {
					finish(with: changes)
				}
			} catch where Self.isCancellation(error) {
				// Cancelled on purpose or superseded by a newer choice.
				if activeTaskID == taskID {
					isRequested = false
				}
				return
			} catch RemoteCatalogue.RemoteError.newerSchema {
				state = CatalogueFiles.readState()
				needsNewerApp = true
				lastError = nil
				// Said once a launch, unless someone asks again.
				if hasShownNewerApp, !isRequested {
					phase = .idle
				} else {
					hasShownNewerApp = true
					phase = .needsNewerApp
					hide(after: 6)
				}
				isRequested = false
				return
			} catch {
				logger.error("Couldn't update the catalogue: \(error)")
				let offline = Self.isOffline(error)
				isOffline = offline
				// Being offline is said only when someone asked. Anything else is always said.
				showsFailure = !offline || isRequested
				if showsFailure {
					let message = Self.message(for: error)
					lastError = message
					phase = .failed(message)
					hide(after: 6)
				} else {
					phase = .idle
				}
				isRequested = false
				return
			}
			force = false
		} while selection != used
		updateUsage()
		scheduleBackgroundRefresh()
	}

	private func show(_ progress: SyncProgress) {
		guard isBusy else { return }
		let now = ContinuousClock.now
		let stageChanged: Bool = if case let .working(current) = phase {
			current.stage != progress.stage
		} else {
			true
		}
		if stageChanged || progress.completed == 0 || progress.completed >= progress.total || now - lastProgressUpdate >= .milliseconds(100) {
			lastProgressUpdate = now
			phase = .working(progress)
		}
	}

	private func apply(_ catalogue: Catalogue) {
		LiveCatalogue.shared.replace(with: catalogue)
		self.catalogue = catalogue
		Task.detached(priority: .utility) {
			WidgetCenter.shared.reloadAllTimelines()
			guard #available(iOS 27.3, macOS 27.3, *) else { return }
			do {
				try await CatalogueIndexer.indexAll()
			} catch {
				// indexAll has logged each kind that failed, and it tries again on the next launch.
				Logger(subsystem: "Pomology", category: "Spotlight").error("Spotlight didn't finish after a catalogue update: \(error)")
			}
		}
	}

	/// Stops whatever is downloading or checking now. A download someone asked for is taken back: the selection goes back to
	/// what it was before, so nothing they cancelled keeps downloading on the next launch.
	func cancelDownload() {
		guard isBusy else { return }
		running?.cancel()
		if isRequested, let previous = selectionBeforeRequest {
			selection = previous
			try? CatalogueFiles.writeSelection(previous)
			if previous.isEmpty {
				showsChooser = true
			}
		}
		selectionBeforeRequest = nil
		isRequested = false
		phase = .idle
		updateUsage()
	}

	private static func isCancellation(_ error: any Error) -> Bool {
		if error is CancellationError { return true }
		return (error as? URLError)?.code == .cancelled
	}

	private func finish(with changes: CatalogueFiles.State.Changes) {
		let shown = isRequested
		selectionBeforeRequest = nil
		isRequested = false
		if showsChooser, !selection.isEmpty {
			showsChooser = false
		}
		guard shown else {
			phase = .idle
			return
		}
		phase = .finished(changes)
		// The result stays up long enough to read, then the banner goes.
		hide(after: 3)
	}

	/// Puts the banner away after a while, unless another check has started since.
	private func hide(after seconds: Double) {
		let shown = phase
		Task {
			try? await Task.sleep(for: .seconds(seconds))
			if phase == shown {
				phase = .idle
			}
		}
	}

	/// Puts the banner away now.
	func dismissBanner() {
		guard !isBusy else { return }
		phase = .idle
	}

	private static func isOffline(_ error: any Error) -> Bool {
		guard let error = error as? URLError else { return false }
		switch error.code {
			case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff, .cannotFindHost, .cannotConnectToHost, .timedOut:
				return true
			default:
				return false
		}
	}

	private static func message(for error: any Error) -> String {
		if isOffline(error) {
			return "You're offline. Connect to the internet to download."
		}
		return (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
	}

	// MARK: Storage

	func updateUsage() {
		let state = state
		Task.detached(priority: .utility) {
			let usage = CatalogueFiles.usage(state: state)
			let cache = CatalogueImages.diskUsage()
			await MainActor.run {
				CatalogueStore.shared.usage = usage
				CatalogueStore.shared.cacheBytes = cache
			}
		}
	}

	func clearPhotoCache() {
		CatalogueImages.clearDisk()
		cacheBytes = 0
	}

	// MARK: Background refresh

	/// Asks iOS to check again in a while, even if the app isn't opened. iOS decides when.
	func scheduleBackgroundRefresh() {
		#if os(iOS)
			let request = BGAppRefreshTaskRequest(identifier: Self.refreshTaskID)
			request.earliestBeginDate = .now.addingTimeInterval(6 * 60 * 60)
			if #available(iOS 27, *) {
				Task { try? await BGTaskScheduler.shared.submitTaskRequest(request) }
			} else {
				try? BGTaskScheduler.shared.submit(request)
			}
		#endif
	}
}
