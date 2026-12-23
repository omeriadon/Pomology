import AppIntents
import SwiftUI

extension View {
	/// Lets Siri resolve "this" and "how heavy is it" to the device on screen, where the system has the new Siri.
	@ViewBuilder func deviceOnScreen(_ id: Device.ID) -> some View {
		if #available(iOS 27.3, macOS 27.3, *) {
			appEntityIdentifier(EntityIdentifier(for: DeviceEntity.self, identifier: id))
		} else {
			self
		}
	}
}
