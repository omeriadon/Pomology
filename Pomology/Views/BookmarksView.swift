import SwiftData
import SwiftUI

struct BookmarksView: View {
	@Environment(\.catalogue) private var catalogue
	@Query private var saved: [SavedDevice]

	var body: some View {
		let devices = catalogue.devices.filter { saved.isOn(\.isBookmarked, for: $0) }
		Group {
			if devices.isEmpty {
				ContentUnavailableView("No Bookmarks", systemImage: "bookmark", description: Text("Devices you bookmark show up here."))
			} else {
				DeviceList(devices: devices)
			}
		}
		.navigationTitle("Bookmarks")
	}
}
