import SwiftUI

/// The HomePod sections that are mostly counts and yes or no, as symbols instead of rows.
extension DeviceConnectivityFeatures {
	static let homePodSections: Set<String> = ["audio", "health"]

	/// Takes one section's rows.
	init(homePod device: Device, rows: [SpecRow]) {
		let rows = Dictionary(rows.map { ($0.property.key, $0) }) { first, _ in first }

		// An unknown value has no tile, so it's never shown as "No".
		func count(_ key: String, _ symbol: String) -> Feature? {
			guard let row = rows[key], let number = row.value.number else { return nil }
			let text = number > 0 ? number.formatted() : nil
			return Feature(id: key, keys: [key], title: row.label, detail: text, symbol: .system(symbol), isAvailable: number > 0, accessibilityValue: text)
		}
		func feature(_ key: String, _ symbol: HardwareSymbol) -> Feature? {
			guard let row = rows[key], let isAvailable = row.value.bool else { return nil }
			return Feature(id: key, keys: [key], title: row.label, symbol: symbol, isAvailable: isAvailable)
		}

		let isMini = device.line == "mini"
		let groups: [[Feature?]] = [
			// Audio
			[
				count("tweeters", "circle.hexagongrid"),
				count("fullRangeDrivers", "hifispeaker"),
				count("passiveRadiators", "dot.radiowaves.left.and.right"),
				count("microphones", "microphone"),
			],
			[
				feature("spatialAudio", .system("person.spatialaudio.fill")),
				feature("dolbyAtmos", .custom("dolby.logo")),
				feature("roomSensing", .system("square.split.bottomrightquarter")),
				feature("soundRecognition", .system("waveform.and.magnifyingglass")),
			],
			[
				feature("stereoPair", .system(isMini ? "homepodmini.2" : "homepod.2")),
				feature("multiroomAudio", .system("homepod.and.homepodmini")),
				feature("surroundSound", .system(isMini ? "homepodmini.and.appletv" : "homepod.and.appletv")),
			],
			// Sensors
			[
				feature("temperatureSensor", .system("thermometer.medium")),
				feature("humiditySensor", .system("humidity")),
			],
		]
		self.init(groups: groups.map { $0.compactMap(\.self) }.filter { !$0.isEmpty })
	}
}

#Preview {
	@Previewable @Environment(\.catalogue) var catalogue
	ScrollView {
		VStack(alignment: .leading, spacing: 16) {
			ForEach(["homepod-2nd-generation", "homepod-mini-2", "homepod-1st-generation"], id: \.self) { id in
				if let device = catalogue.device(id) {
					let rows = catalogue.rows(for: device).filter { $0.property.section == "audio" }
					let features = DeviceConnectivityFeatures(homePod: device, rows: rows)
					Text(device.name).font(.headline)
					features
					SpecRows(rows: rows.filter { !features.shownKeys.contains($0.property.key) }, filtersByVisibility: false)
				}
			}
		}
		.padding()
	}
	.fontDesign(.monospaced)
}

// As wide as the page's column on a phone.
#Preview("Phone", traits: .fixedLayout(width: 323, height: 900)) {
	@Previewable @Environment(\.catalogue) var catalogue
	ScrollView {
		VStack(alignment: .leading, spacing: 16) {
			ForEach(["homepod-2nd-generation", "homepod-mini"], id: \.self) { id in
				if let device = catalogue.device(id) {
					Text(device.name).font(.headline)
					DeviceConnectivityFeatures(homePod: device, rows: catalogue.rows(for: device).filter { $0.property.section == "audio" })
				}
			}
		}
	}
	.fontDesign(.monospaced)
}

#Preview("Sensors", traits: .fixedLayout(width: 323, height: 340)) {
	@Previewable @Environment(\.catalogue) var catalogue
	VStack(alignment: .leading, spacing: 16) {
		ForEach(["homepod-2nd-generation", "homepod-1st-generation"], id: \.self) { id in
			if let device = catalogue.device(id) {
				Text(device.name).font(.headline)
				DeviceConnectivityFeatures(homePod: device, rows: catalogue.rows(for: device).filter { $0.property.section == "health" })
			}
		}
	}
	.fontDesign(.monospaced)
}
