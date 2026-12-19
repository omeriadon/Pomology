import Foundation
import SwiftData

/// A comparison someone saved to come back to. It syncs through iCloud with the saved devices.
/// CloudKit needs every property to have a default.
@Model
final class SavedComparison {
	var name: String = ""
	/// A `DeviceCategory` raw value. A comparison is always of one kind of device.
	var category: String = ""
	/// In the order the columns were shown.
	var deviceIDs: [String] = []
	var savedAt: Date = Date.now
	/// Property keys of the specs hidden in this comparison only. Comparisons saved before this existed have none.
	var hiddenSpecs: [String] = []

	init(name: String, category: DeviceCategory, deviceIDs: [String]) {
		self.name = name
		self.category = category.rawValue
		self.deviceIDs = deviceIDs
	}

	var deviceCategory: DeviceCategory? {
		DeviceCategory(rawValue: category)
	}

	/// Whether this is the comparison now on screen. Order doesn't matter.
	func matches(_ deviceIDs: [String], in category: DeviceCategory) -> Bool {
		self.category == category.rawValue && Set(self.deviceIDs) == Set(deviceIDs)
	}
}
