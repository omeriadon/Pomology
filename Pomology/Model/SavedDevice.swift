import Foundation
import SwiftData

/// What someone has saved about a device. Only this syncs, never the catalogue.
/// CloudKit needs every property to have a default and can't enforce unique IDs,
/// so two Macs can each create a record for the same device. Reads merge them.
@Model
final class SavedDevice {
	var deviceID: String = ""
	var isBookmarked: Bool = false
	var isOwned: Bool = false

	init(deviceID: String) {
		self.deviceID = deviceID
	}
}

extension [SavedDevice] {
	func isOn(_ flag: KeyPath<SavedDevice, Bool>, for device: Device) -> Bool {
		contains { $0.deviceID == device.id && $0[keyPath: flag] }
	}

	func toggle(_ flag: ReferenceWritableKeyPath<SavedDevice, Bool>, for device: Device, in context: ModelContext) {
		let newValue = !isOn(flag, for: device)
		var records = filter { $0.deviceID == device.id }
		if records.isEmpty {
			let record = SavedDevice(deviceID: device.id)
			context.insert(record)
			records = [record]
		}
		for record in records { record[keyPath: flag] = newValue }
	}
}
