import SwiftUI

/// The distance past which a screen's pixels are too small to tell apart, from its pixel density.
struct RetinaDistanceView: View {
	@Environment(\.catalogue) private var catalogue
	@State private var device: Device?
	@State private var eyeDistance = 40.0

	/// One arcminute, the smallest detail normal eyesight can pick out, in radians.
	private static let arcminute = Double.pi / 10800

	private var devices: [Device] {
		catalogue.devices.filter { $0.screenNumber("pixelDensity") != nil }
	}

	var body: some View {
		Form {
			Section {
				DevicePickerRow(title: "Device", device: $device, devices: devices)
			}
			if let device, let density = device.screenNumber("pixelDensity") {
				let pitch = 25.4 / density
				let distance = pitch / tan(Self.arcminute)
				Section("Retina Distance") {
					LabeledContent("Beyond", value: "\((distance / 10).trimmed()) cm (\((distance / 25.4).trimmed()) in)")
						.font(.headline)
					Text(distance / 10 <= eyeDistance
						? "At \(eyeDistance.trimmed(0)) cm, individual pixels are too small to see."
						: "At \(eyeDistance.trimmed(0)) cm, you're closer than that, so pixels can be made out.")
					VStack(alignment: .leading) {
						Text("Your distance: \(eyeDistance.trimmed(0)) cm")
							.font(.caption)
							.foregroundStyle(.secondary)
						Slider(value: $eyeDistance, in: 10 ... 100, step: 1)
					}
				}
				Section {
					line("Pixel density", "\(density.trimmed()) ppi")
					line("Pixel size", "25.4 mm ÷ \(density.trimmed()) = \(pitch.trimmed(4)) mm")
					line("Smallest visible detail", "1 arcminute (1/60 of a degree)")
					line("Distance", "\(pitch.trimmed(4)) mm ÷ tan(1′) = \(distance.trimmed(0)) mm")
				} header: {
					Text("The Maths")
				} footer: {
					Text("One arcminute is the usual measure of 20/20 eyesight. Sharper eyes need to be further away.")
				}
			} else {
				Section {
					UtilityPrompt(title: "Choose a Device", symbol: "eye", message: "See how far away its pixels stop being visible.")
				}
			}
		}
		.formStyle(.grouped)
	}

	private func line(_ title: String, _ value: String) -> some View {
		LabeledContent(title) {
			Text(value)
				.fontDesign(.monospaced)
				.multilineTextAlignment(.trailing)
		}
	}
}
