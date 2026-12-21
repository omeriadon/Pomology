import SwiftUI

/// Single-core and multi-core bars for one set of scores. A score that's unknown has no bar.
struct ScoreBars: View {
	@Environment(\.catalogue) private var catalogue
	let single: Double?
	let multi: Double?

	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			if let single {
				ScoreBar(kind: .single, value: single, maximum: catalogue.performance.maxSingle)
			}
			if let multi {
				ScoreBar(kind: .multi, value: multi, maximum: catalogue.performance.maxMulti)
			}
		}
	}
}
