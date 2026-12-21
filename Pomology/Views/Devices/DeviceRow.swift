import SwiftUI

struct DeviceRow: View {
	let device: Device
	var title: String?
	var detail: String?
	var isBookmarked = false
	var isOwned = false
	var isCurrentDevice = false

	var body: some View {
		CatalogueRow(
			title: title ?? device.name,
			detail: detail ?? (isCurrentDevice ? "This Device" : nil),
			isOwned: isOwned,
			isBookmarked: isBookmarked
		) { _ in
			DeviceArt(device: device)
		}
	}
}
