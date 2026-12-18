import SwiftUI

/// Two devices laid over each other at one scale, so their sizes can be seen against each other.
struct SizeCompareView: View {
	@Environment(\.catalogue) private var catalogue
	@State private var first: Device?
	@State private var second: Device?

	private var devices: [Device] { catalogue.devices.filter { DeviceOutline($0) != nil } }

	var body: some View {
		Form {
			Section {
				DevicePickerRow(title: "First", device: $first, devices: devices)
				DevicePickerRow(title: "Second", device: $second, devices: devices)
			}
			let outlines = [first, second].compactMap(\.self).compactMap { DeviceOutline($0) }
			if outlines.isEmpty {
				Section {
					UtilityPrompt(title: "Choose Two Devices", symbol: "square.on.square", message: "Their outlines and screens are drawn at the same scale.")
				}
			} else {
				let tints: [Color] = [.blue, .orange]
				Section {
					GeometryReader { proxy in
						let widest = outlines.map(\.width).max() ?? 1
						let tallest = outlines.map(\.height).max() ?? 1
						let scale = min((proxy.size.width - 32) / widest, (proxy.size.height - 32) / tallest)
						ZStack(alignment: .bottom) {
							ForEach(Array(outlines.enumerated()), id: \.offset) { index, outline in
								OutlineShape(outline: outline, scale: scale, tint: tints[index], showsScreen: true)
							}
						}
						.frame(maxWidth: .infinity, maxHeight: .infinity)
					}
					.frame(height: 380)
				}
				Section {
					legend(outlines, tints: tints)
				}
			}
		}
		.formStyle(.grouped)
	}

	private func legend(_ outlines: [DeviceOutline], tints: [Color]) -> some View {
		VStack(alignment: .leading, spacing: 4) {
			ForEach(Array(outlines.enumerated()), id: \.offset) { index, outline in
				HStack(spacing: 8) {
					Circle()
						.fill(tints[index])
						.frame(width: 10, height: 10)
					Text("\(outline.device.name): \(outline.width.trimmed()) × \(outline.height.trimmed()) mm, \(outline.view.lowercased())")
						.font(.footnote)
				}
			}
			Text("Drawn to the same scale, bottom aligned. Screens sit where their bezels put them, and are drawn centred where those aren't known.")
				.font(.caption)
				.foregroundStyle(.secondary)
			ForEach(Array(outlines.enumerated()), id: \.offset) { _, outline in
				if !outline.notes.isEmpty {
					Text("\(outline.device.name): \(outline.notes.joined(separator: " "))")
						.font(.caption)
						.foregroundStyle(.secondary)
				}
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}
