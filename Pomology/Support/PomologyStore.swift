import SwiftData

/// The one SwiftData container for saved devices and comparisons. Every window shares it, so iCloud never sees two
/// stores with the same name.
enum PomologyStore {
	static let container: ModelContainer = {
		do {
			return try ModelContainer(for: SavedDevice.self, OwnedColour.self, SavedComparison.self, configurations: ModelConfiguration("Pomology"))
		} catch {
			// The catalogue still works without saved devices, so don't crash over them.
			let temporary = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
			return try! ModelContainer(for: SavedDevice.self, OwnedColour.self, SavedComparison.self, configurations: temporary)
		}
	}()
}
