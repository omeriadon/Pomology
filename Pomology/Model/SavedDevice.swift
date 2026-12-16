import Foundation
import SwiftData

/// What someone has saved about a device or accessory, apart from owning it. Only this and `OwnedColour` sync,
/// never the catalogue.
/// CloudKit needs every property to have a default and can't enforce unique IDs,
/// so two Macs can each create a record for the same device. Reads merge them.
@Model
final class SavedDevice {
	/// A device's or an accessory's ID. The two never clash.
	var deviceID: String = ""
	var isBookmarked: Bool = false

	init(deviceID: String) {
		self.deviceID = deviceID
	}
}

/// One colour of a device or accessory that someone owns.
///
/// This record is the only thing that says something is owned: there's no "owned" flag anywhere, so owning
/// without a colour can't be stored. It can only be made from a colour.
@Model
final class OwnedColour {
	var itemID: String = ""
	/// CloudKit insists on a default. Reads skip a record left with it.
	var colourID: String = ""

	init(itemID: String, colour: Finish) {
		self.itemID = itemID
		colourID = colour.id
	}
}
