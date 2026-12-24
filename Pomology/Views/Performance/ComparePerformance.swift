import SwiftUI

/// Pomology Score bars for devices side by side in Compare, with every Geekbench version under them. Shows nothing when no device has a score.
struct ComparePerformance: View {
	@State private var showsGeekbench = false
	let devices: [Device]

	var body: some View {
		let scores = devices.map { $0.specs[Benchmark.scoreKey]?.value.number }
		let versions = Benchmark.versions.compactMap { version -> (version: Int, scores: [GeekbenchScores?])? in
			let results = devices.map { GeekbenchScores(version: version, device: $0) }
			return results.contains { $0 != nil } ? (version, results) : nil
		}
		if scores.contains(where: { $0 != nil }) || !versions.isEmpty {
			VStack(alignment: .leading, spacing: 10) {
				Label("Pomology Score", systemImage: "speedometer")
					.font(.title3.bold())
					.accessibilityAddTraits(.isHeader)
				columns(scores) { score in
					if let score {
						ScoreBar(value: score)
					} else {
						Text("Unknown").font(.caption).foregroundStyle(.tertiary)
					}
				}
				if !versions.isEmpty {
					DisclosureGroup("Geekbench Scores", isExpanded: $showsGeekbench) {
						VStack(alignment: .leading, spacing: 12) {
							ForEach(versions, id: \.version) { entry in
								Divider()
								Text("Geekbench \(entry.version)")
									.font(.subheadline)
									.foregroundStyle(.secondary)
								columns(entry.scores) { result in
									if let result {
										if let single = result.single { line("Single", single) }
										if let multi = result.multi { line(Benchmark.hasSingleCore(entry.version) ? "Multi" : "All Cores", multi) }
									} else {
										Text(verbatim: "–").foregroundStyle(.tertiary)
									}
								}
							}
						}
						.padding(.top, 8)
					}
				}
			}
			.padding(.horizontal, 12)
		}
	}

	private func line(_ title: LocalizedStringKey, _ value: Double) -> some View {
		// On a narrow phone with three devices, the name goes above its score.
		ViewThatFits(in: .horizontal) {
			HStack(alignment: .firstTextBaseline) {
				Text(title).foregroundStyle(.secondary)
				Spacer(minLength: 8)
				Text(value.scoreText).monospacedDigit()
			}
			VStack(alignment: .leading, spacing: 2) {
				Text(title).foregroundStyle(.secondary)
				Text(value.scoreText).monospacedDigit()
			}
		}
		.font(.callout)
	}

	/// One column for each device, lined up with the names above.
	private func columns<Value>(_ values: [Value], @ViewBuilder content: @escaping (Value) -> some View) -> some View {
		HStack(alignment: .top, spacing: 12) {
			ForEach(Array(values.enumerated()), id: \.offset) { _, value in
				VStack(alignment: .leading, spacing: 4) { content(value) }
					.frame(maxWidth: .infinity, alignment: .leading)
					.accessibilityElement(children: .combine)
			}
			if devices.count == 1 { CompareEmptyColumn() }
		}
	}
}
