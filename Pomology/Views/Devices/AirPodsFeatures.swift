import SwiftUI

/// The AirPods sections that are mostly yes or no, as symbols instead of rows.
extension DeviceConnectivityFeatures {
	static let airPodsSections: Set<String> = ["audio", "chargingCase", "health"]

	/// Takes one section's rows, or one charging case's.
	init(airPodsRows rows: [SpecRow], parts: [String: Part] = [:]) {
		let rows = Dictionary(rows.map { ($0.property.key, $0) }) { first, _ in first }

		// An unknown value has no tile, so it's never shown as "No".
		func feature(_ key: String, _ symbol: HardwareSymbol) -> Feature? {
			guard let row = rows[key], let isAvailable = row.value.bool else { return nil }
			return Feature(id: key, keys: [key], title: row.label, symbol: symbol, isAvailable: isAvailable)
		}

		let connector = rows["chargingCaseConnector"]?.value.string.map { name in
			let title = CatalogueTranslation.text(name)
			return Feature(id: "chargingCaseConnector", keys: ["chargingCaseConnector"], title: title, symbol: Device.portSymbol(for: name), isAvailable: true)
		}

		let ultraWideband = rows["chargingCaseUltraWideband"].flatMap { row in
			row.value.string.map { id in
				let part = parts[id]
				return Feature(
					id: "chargingCaseUltraWideband", keys: ["chargingCaseUltraWideband"], title: part?.name ?? row.label,
					symbol: .system("dot.radiowaves.left.and.right"), isAvailable: id != "none", route: part.map { .part($0.id) }
				)
			}
		}

		let waterRating = rows["chargingCaseWaterRating"].flatMap { row in
			row.value.string.map { rating in
				let isRated = rating != "None"
				return Feature(
					id: "chargingCaseWaterRating", keys: ["chargingCaseWaterRating"], title: row.label, detail: isRated ? rating : nil,
					symbol: .system("drop"), isAvailable: isRated, accessibilityValue: isRated ? rating : nil
				)
			}
		}

		var hearing: [Feature] = []
		if let value = rows["hearingHealth"]?.value, value != .null {
			let symbols = [
				("Loud Sound Reduction", "ear.trianglebadge.exclamationmark"), ("Hearing Protection", "ear"),
				("Hearing Test", "ear.badge.checkmark"), ("Hearing Aid", "hearingdevice.ear"),
			]
			hearing = symbols.compactMap { name, symbol in
				let isAvailable = value.strings.contains(name)
				// No AirPods in the catalogue list this one yet, so it only shows once some do.
				if name == "Hearing Protection", !isAvailable { return nil }
				return Feature(id: "hearingHealth.\(name)", keys: ["hearingHealth"], title: CatalogueTranslation.text(name), symbol: .system(symbol), isAvailable: isAvailable)
			}
		}

		let groups: [[Feature?]] = [
			// Audio
			[
				feature("activeNoiseCancellation", .system("waveform.slash")),
				feature("transparencyMode", .system("ear.badge.waveform")),
				feature("adaptiveAudio", .system("circle.lefthalf.filled")),
				feature("conversationAwareness", .system("person.2.wave.2")),
				feature("personalisedVolume", .system("speaker.wave.2")),
				feature("pressureEqualisation", .system("gauge.with.dots.needle.50percent")),
			],
			[
				feature("adaptiveEQ", .system("slider.vertical.3")),
				feature("spatialAudioHeadTracking", .system("person.spatialaudio.fill")),
				feature("losslessAudio", .custom("apple.music.lossless")),
				feature("voiceIsolation", .system("waveform.badge.mic")),
				feature("liveTranslation", .system("translate")),
			],
			hearing,
			// Charging case
			[
				connector,
				feature("chargingCaseMagSafe", .custom("magsafe.charger")),
				feature("chargingCaseQi", .custom("wirelesscharging")),
				feature("chargingCaseAppleWatchCharger", .system("applewatch")),
			],
			[
				feature("chargingCaseSpeaker", .system("speaker.wave.2")),
				feature("chargingCaseLanyardLoop", .system("lanyardcard")),
				ultraWideband,
				waterRating,
			],
			// Health and sensors
			[
				feature("heartRateSensor", .system("heart")),
				feature("skinDetectSensor", .system("ear")),
				feature("gyroscope", .system("gyroscope")),
				feature("motionAccelerometer", .system("move.3d")),
				feature("speechAccelerometer", .system("person.wave.2")),
			],
		]
		self.init(groups: groups.map { $0.compactMap(\.self) }.filter { !$0.isEmpty })
	}
}

/// One AirPods section: its symbols, then rows for what symbols can't say. Each charging case has its own.
struct AirPodsFeaturesSection: View {
	/// The size diagram draws the case and gives its weight.
	private static let measurements: Set<String> = ["chargingCaseHeight", "chargingCaseWidth", "chargingCaseDepth", "chargingCaseWeight"]

	@Environment(\.catalogue) private var catalogue
	let rows: [SpecRow]

	var body: some View {
		let groups = rows.reduce(into: [String?]()) { if !$0.contains($1.group) { $0.append($1.group) } }
		VStack(alignment: .leading, spacing: 28) {
			ForEach(groups, id: \.self) { group in
				let groupRows = rows.filter { $0.group == group }
				let features = DeviceConnectivityFeatures(airPodsRows: groupRows, parts: catalogue.parts)
				let excluded = features.shownKeys.union(Self.measurements)
				VStack(alignment: .leading, spacing: 14) {
					if let group {
						Text(group).font(.headline)
					}
					features
					SpecRows(rows: groupRows.filter { !excluded.contains($0.property.key) }, showsGroupNames: false)
				}
			}
		}
	}
}

#Preview("Phone, light", traits: .fixedLayout(width: 390, height: 1900)) {
	@Previewable @Environment(\.catalogue) var catalogue
	NavigationStack { ScrollView {
		VStack(alignment: .leading, spacing: 24) {
			if let device = catalogue.device("airpods-pro-3") {
				ForEach(["audio", "chargingCase", "health"], id: \.self) { section in
					AirPodsFeaturesSection(rows: catalogue.rows(for: device).filter { $0.property.section == section })
				}
			}
		}
		.padding()
	} }
	.fontDesign(.monospaced)
	.environment(Browser())
	.background(.background)
	.preferredColorScheme(.light)
}

#Preview("Two cases, wide, dark", traits: .fixedLayout(width: 720, height: 2100)) {
	@Previewable @Environment(\.catalogue) var catalogue
	ScrollView {
		VStack(alignment: .leading, spacing: 24) {
			if let device = catalogue.device("airpods-2nd-generation") {
				ForEach(["audio", "chargingCase", "health"], id: \.self) { section in
					AirPodsFeaturesSection(rows: catalogue.rows(for: device).filter { $0.property.section == section })
				}
			}
		}
		.padding()
	}
	.fontDesign(.monospaced)
	.environment(Browser())
	.preferredColorScheme(.dark)
}
