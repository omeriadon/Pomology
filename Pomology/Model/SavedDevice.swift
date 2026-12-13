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

	func isBookmarked(_ group: DeviceGroup) -> Bool {
		group.variants.contains { isOn(\.isBookmarked, for: $0) }
	}

	func toggleBookmark(for group: DeviceGroup, in context: ModelContext) {
		if isBookmarked(group) {
			let ids = Set(group.variants.map(\.id))
			for record in self where ids.contains(record.deviceID) {
				record.isBookmarked = false
			}
		} else {
			toggle(\.isBookmarked, for: group.primary, in: context)
		}
	}

	func isOwned(_ device: Device, currentDeviceID: String?) -> Bool {
		device.id == currentDeviceID || isOn(\.isOwned, for: device)
	}

	func isAnyOwned(in group: DeviceGroup, currentDeviceID: String?) -> Bool {
		group.variants.contains { isOwned($0, currentDeviceID: currentDeviceID) }
	}

	func preferredVariant(in group: DeviceGroup, currentDeviceID: String?) -> Device {
		if let currentDeviceID, let current = group.variant(id: currentDeviceID) {
			return current
		}
		if let owned = group.variants.first(where: { isOwned($0, currentDeviceID: currentDeviceID) }) {
			return owned
		}
		return group.primary
	}

	func toggleOwned(for device: Device, currentDeviceID: String?, in context: ModelContext) {
		guard device.id != currentDeviceID else { return }
		toggle(\.isOwned, for: device, in: context)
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
