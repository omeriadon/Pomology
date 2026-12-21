import SwiftUI

/// A device, or a group of its variants, as a row on the Search screen.
struct HubDeviceRow: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(SavedLibrary.self) private var saved
	let entry: DeviceEntry

	var body: some View {
		let device = entry.primary
		let currentDeviceID = catalogue.currentDevice?.id
		let isCurrent = entry.variants.contains { $0.id == currentDeviceID }
		RouteLink(route: .device(device.id)) {
			HubRow(
				title: entry.title,
				detail: isCurrent ? "This Device" : (entry.isCombined ? "\(entry.variants.count) variants" : nil),
				isOwned: entry.variants.contains { saved.isOwned($0, currentDeviceID: currentDeviceID) },
				isBookmarked: entry.variants.contains { saved.isBookmarked($0) }
			) { _ in
				DeviceArt(device: device)
			}
		}
		.modifier(DeviceRowActions(entry: entry))
	}
}
