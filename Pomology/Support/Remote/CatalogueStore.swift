import Foundation
import Observation
import OSLog
import WidgetKit
#if os(iOS)
	import BackgroundTasks
#endif

/// Keeps the catalogue current with GitHub, and tells the screens how an update is going.
@Observable final class CatalogueStore {
	enum Phase: Equatable {
		case idle
		/// Asking GitHub whether anything changed. Usually over in a moment, so nothing shows for it.
		case checking
		case downloading(SyncProgress)
		/// Reading the new data before it replaces the old.
		case applying
		/// Done, with what changed. Nothing changed when it's empty.
		case finished(CatalogueFiles.State.Changes)
		case failed(String)
		/// GitHub has data this version can't read.
		case needsNewerApp
	}

	static let shared = CatalogueStore()
	static let refreshTaskID = "omeriadon.Pomology.catalogue-refresh"

	/// The catalogue every screen reads.
	private(set) var catalogue: Catalogue
	private(set) var phase = Phase.idle
	/// What the last check found, kept between launches.
	private(set) var state: CatalogueFiles.State?
	/// Whether someone asked for this check, so its result is worth showing even when nothing changed.
	private(set) var isRequested = false
	/// The size of the photos kept on this device.
	private(set) var photoBytes: Int64 = 0

	private var running: Task<Void, Never>?
	private let logger = Logger(subsystem: "Pomology", category: "Sync")

	private init() {
		catalogue = LiveCatalogue.shared.catalogue
		state = CatalogueFiles.readState()
	}

	var isBusy: Bool {
		switch phase {
			case .checking, .downloading, .applying: true
			default: false
		}
	}

	var lastChecked: Date? { state?.checked }
	var lastUpdated: Date? { state?.updated }
	/// The commit the data comes from, shortened as GitHub shows it.
	var commit: String? { state?.manifest.map { String($0.commit.prefix(7)) } }

	/// Checks when the last check was longer ago than `interval`.
	func refreshIfStale(after interval: TimeInterval) {
		if let checked = state?.checked, Date.now.timeIntervalSince(checked) < interval {
			return
		}
		refresh()
	}

	/// Checks GitHub now. A check someone asked for always shows its result, and skips the shortcut for an unchanged manifest.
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
		phase = .checking
		do {
			let outcome = try await CatalogueSync.shared.run(force: force) { progress in
				Task { @MainActor in
					CatalogueStore.shared.show(progress)
				}
			}
			switch outcome {
				case let .upToDate(state):
					self.state = state
					finish(with: CatalogueFiles.State.Changes())
				case let .updated(catalogue, state):
					phase = .applying
					let changed = state.changes != self.state?.changes || state.dataIndex != self.state?.dataIndex
					self.state = state
					LiveCatalogue.shared.replace(with: catalogue)
					self.catalogue = catalogue
					WidgetCenter.shared.reloadAllTimelines()
					Task.detached(priority: .utility) {
						try? await CatalogueIndexer.indexAll()
					}
					finish(with: changed ? (state.changes ?? CatalogueFiles.State.Changes()) : CatalogueFiles.State.Changes())
			}
		} catch RemoteCatalogue.RemoteError.newerSchema {
			state = CatalogueFiles.readState()
			phase = .needsNewerApp
		} catch {
			logger.error("Couldn't update the catalogue: \(error)")
			phase = .failed(Self.message(for: error))
			isRequested = false
		}
		updatePhotoBytes()
		scheduleBackgroundRefresh()
	}

	private func show(_ progress: SyncProgress) {
		guard isBusy else { return }
		phase = .downloading(progress)
	}

	private func finish(with changes: CatalogueFiles.State.Changes) {
		phase = .finished(changes)
		let shown = !changes.isEmpty || isRequested
		isRequested = false
		// The result stays up long enough to read, then the banner goes.
		Task {
			try? await Task.sleep(for: .seconds(shown ? 4 : 0))
			if case .finished = phase {
				phase = .idle
			}
		}
	}

	private static func message(for error: any Error) -> String {
		if let error = error as? URLError {
			switch error.code {
				case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed:
					return "You're offline. Pomology is showing the data it has."
				case .timedOut, .cannotFindHost, .cannotConnectToHost:
					return "GitHub didn't answer. Pomology is showing the data it has."
				default:
					break
			}
		}
		return (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
	}

	// MARK: Photos

	func updatePhotoBytes() {
		Task.detached(priority: .utility) {
			let bytes = CatalogueImages.diskUsage()
			await MainActor.run {
				CatalogueStore.shared.photoBytes = bytes
			}
		}
	}

	func clearPhotos() {
		CatalogueImages.clearDisk()
		photoBytes = 0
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
