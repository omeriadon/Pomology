import SwiftUI

/// Geekbench 6 bars for devices side by side in Compare. Shows nothing when no device has a score.
struct ComparePerformance: View {
	@Environment(\.catalogue) private var catalogue
	let devices: [Device]

	var body: some View {
		let scores = devices.map { device in
			(device.specs["geekbenchSingleCore"]?.value.number, device.specs["geekbenchMultiCore"]?.value.number)
		}
		if scores.contains(where: { $0.0 != nil || $0.1 != nil }) {
			VStack(alignment: .leading, spacing: 10) {
				Label("Geekbench 6", systemImage: "speedometer")
					.font(.title3.bold())
					.accessibilityAddTraits(.isHeader)
				HStack(alignment: .top, spacing: 12) {
					ForEach(Array(zip(devices, scores).enumerated()), id: \.offset) { _, pair in
						VStack(alignment: .leading, spacing: 8) {
							if pair.1.0 == nil, pair.1.1 == nil {
								Text("Unknown").font(.caption).foregroundStyle(.tertiary)
							}
							ScoreBars(single: pair.1.0, multi: pair.1.1)
						}
						.frame(maxWidth: .infinity, alignment: .leading)
						.accessibilityElement(children: .contain)
					}
					if devices.count == 1 { CompareEmptyColumn() }
				}
			}
			.padding(.horizontal, 12)
		}
	}
}
