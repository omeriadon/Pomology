import CloudKit
import SwiftData

/// Keeps saved devices fresh. CloudKit usually pushes changes by itself, but a window left
/// open can miss a push, so this checks in every 15 minutes.
///
/// Holding `CKContainer` also makes the app link CloudKit. Without that link the macOS
/// sandbox never grants access to the CloudKit daemon, and sync fails with "Sandbox restriction".
enum CloudSync {
	static let interval: Duration = .seconds(900)

	/// Saves what's pending and opens a connection to the CloudKit daemon.
	static func nudge(context: ModelContext) async {
		if context.hasChanges {
			try? context.save()
		}
		_ = try? await CKContainer.default().accountStatus()
	}

	/// Nudges until the window closes.
	static func keepFresh(context: ModelContext) async {
		while !Task.isCancelled {
			do {
				try await Task.sleep(for: interval)
			} catch {
				return
			}
			await nudge(context: context)
		}
	}
}
