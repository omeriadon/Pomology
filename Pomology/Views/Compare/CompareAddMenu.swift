import SwiftUI

struct CompareAddMenu: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	let category: DeviceCategory

	var body: some View {
		Menu("Add Device", systemImage: "plus") {
			ForEach(catalogue.devices(in: category).filter { !browser.isCompared($0) }) { device in
				Button(device.name) { browser.toggleCompared(device) }
			}
		}
	}
}
