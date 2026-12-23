import SwiftUI

/// One device: its photo, and its name, colour and year.
struct DeviceShareCard: View {
	let device: Device
	let finish: Finish?

	var body: some View {
		ShowcaseShareCard(title: device.name) {
			ShareCardPhoto(device: device, finish: finish)
				.padding(20)
		} lines: {
			if let finish {
				Text(finish.name)
			}
			if let releaseLine = ShareCardDate.monthYear(device.released, year: device.year) {
				Text(releaseLine)
			}
		}
	}
}
