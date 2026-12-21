import SwiftUI

/// One device: its photo on a white top third, and its name, colour and year on a solid black base.
/// It's always this look, so it ignores the appearance the share sheet would otherwise offer.
struct DeviceShareCard: View {
	let device: Device
	let finish: Finish?

	var body: some View {
		VStack(spacing: 0) {
			ShareCardPhoto(device: device, finish: finish)
				.padding(20)
				.frame(maxWidth: .infinity)
				.frame(height: ShareCardLayout.size.height * 0.45)
				.background(Color.white)
				// The photo is the light version, whatever the app's appearance.
				.environment(\.colorScheme, .light)
			VStack(alignment: .leading, spacing: 8) {
				Text(device.name)
					.font(.system(size: 30, weight: .bold, design: .monospaced))
					.lineLimit(3)
				VStack(alignment: .leading, spacing: 2) {
					if let finish {
						Text(finish.name)
					}
					if let releaseLine {
						Text(releaseLine)
					}
				}
				.font(.system(.body, design: .monospaced))
				.foregroundStyle(.secondary)
				.lineLimit(1)
				Spacer(minLength: 12)
				ShareCardFooter(large: true)
			}
			.foregroundStyle(.white)
			.padding(28)
			.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
			.background(Color.black)
			.environment(\.colorScheme, .dark)
		}
		.frame(width: ShareCardLayout.size.width, height: ShareCardLayout.size.height)
		.clipShape(.rect(cornerRadius: 20, style: .continuous))
		// The same text size for everyone, so a card always fits its frame.
		.dynamicTypeSize(.large)
	}

	/// Such as "September 2017". Only the year when the catalogue doesn't know the month, so nothing is made up.
	private var releaseLine: String? {
		let parts = (device.released ?? "").split(separator: "-").compactMap { Int($0) }
		guard let year = parts.first ?? device.year else { return nil }
		var calendar = Calendar(identifier: .gregorian)
		calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
		guard parts.count >= 2, let month = calendar.date(from: DateComponents(year: year, month: parts[1], day: 1)) else {
			return String(year)
		}
		let formatter = DateFormatter()
		formatter.locale = Locale(identifier: "en_AU")
		formatter.timeZone = TimeZone(identifier: "UTC")
		formatter.dateFormat = "LLLL yyyy"
		return formatter.string(from: month)
	}
}
