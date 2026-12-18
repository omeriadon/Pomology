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
	private(set) var phase = Phase.idle
	/// What the last check found, kept between launches.
	private(set) var state: CatalogueFiles.State?
	/// What someone chose to download.
	private(set) var selection: CatalogueFiles.Selection
	/// What can be downloaded, with sizes. Nil until the server has been asked once.
	private(set) var manifest: RemoteCatalogue.Manifest?
	/// Whether the download sheet is up. It opens when nothing is chosen, and stays open until the first download is done.
	var showsChooser = false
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

	private var showsFailure = false
	private var hasShownNewerApp = false
	private var running: Task<Void, Never>?
	private let logger = Logger(subsystem: "Pomology", category: "Sync")

	private init() {
		catalogue = LiveCatalogue.shared.catalogue
		state = CatalogueFiles.readState()
		selection = CatalogueFiles.readSelection()
		manifest = state?.manifest
	}

	var isBusy: Bool {
		switch phase {
			case .checking, .working: true
			default: false
		}
	}

	/// Nothing is chosen, so there's nothing to show yet.
	var needsChoice: Bool { selection.isEmpty }

	/// The collections someone can pick, in the order the server lists them.
	var collections: [RemoteCatalogue.Collection] {
		manifest?.collections.filter { !$0.required } ?? []
	}

	/// Whether the update banner is up: only for work someone asked for outside the chooser, or a failure worth saying.
	var showsBanner: Bool {
		switch phase {
			case .idle, .checking: false
			case .working, .finished: isRequested && !showsChooser
			case .failed: showsFailure && !showsChooser
			case .needsNewerApp: true
		}
	}

	var lastChecked: Date? { state?.checked }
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
		self.selection = selection
		try? CatalogueFiles.writeSelection(selection)
		refresh(requested: true)
	}

	/// Adds or removes one collection's data.
	func setDownloaded(_ downloaded: Bool, for collection: RemoteCatalogue.Collection) {
		var selection = selection
		if downloaded {
			selection.collections.insert(collection.id)
		} else {
			selection.collections.remove(collection.id)
			selection.offlinePhotos.remove(collection.id)
		}
		choose(selection)
		if selection.isEmpty {
			showsChooser = true
		}
	}

	/// Keeps one collection's photos offline, or lets them download as they're shown.
	func setPhotosOffline(_ offline: Bool, for collection: RemoteCatalogue.Collection) {
		var selection = selection
		if offline {
			selection.offlinePhotos.insert(collection.id)
		} else {
			selection.offlinePhotos.remove(collection.id)
		}
		choose(selection)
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
		running = Task {
			await run(force: requested)
			running = nil
		}
	}

	/// For background refresh, which has to know when the work ends.
	func refreshAndWait() async {
		refresh()
		await running?.value
	}

	private func run(force: Bool) async {
		var force = force
		var used: CatalogueFiles.Selection
		repeat {
			used = selection
			guard !used.isEmpty else {
				phase = .idle
				isRequested = false
				return
			}
			phase = .checking
			do {
				let outcome = try await CatalogueSync.shared.run(selection: used, force: force) { progress in
					Task { @MainActor in
						CatalogueStore.shared.show(progress)
					}
				}
				var changes = CatalogueFiles.State.Changes()
				switch outcome {
					case let .upToDate(state):
						self.state = state
					case let .updated(catalogue, state):
						if state.dataIndex != self.state?.dataIndex {
							changes = state.changes ?? changes
						}
						self.state = state
						apply(catalogue)
				}
				manifest = state?.manifest ?? manifest
				try await CatalogueSync.shared.syncOfflinePhotos(used) { progress in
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
		phase = .working(progress)
	}

	private func apply(_ catalogue: Catalogue) {
		LiveCatalogue.shared.replace(with: catalogue)
		self.catalogue = catalogue
		WidgetCenter.shared.reloadAllTimelines()
		Task.detached(priority: .utility) {
			try? await CatalogueIndexer.indexAll()
		}
	}

	private func finish(with changes: CatalogueFiles.State.Changes) {
		let shown = isRequested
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
			try? BGTaskScheduler.shared.submit(request)
		#endif
	}
}
