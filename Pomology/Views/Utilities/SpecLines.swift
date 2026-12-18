import Defaults
import SwiftUI

/// Some of one device's specs, as rows with their notes, for the utilities that answer a question from a few of them.
struct SpecLines: View {
	@Environment(\.catalogue) private var catalogue
	@Default(.units) private var units
	let device: Device
	let keys: [String]

	var body: some View {
		ForEach(keys, id: \.self) { key in
			if let row = catalogue.row(key, for: device) {
				VStack(alignment: .leading, spacing: 2) {
					LabeledContent(row.label) {
						SpecFormatter(units: units, catalogue: catalogue).text(row)
							.foregroundStyle(row.isKnown ? .primary : .tertiary)
					}
					if let note = row.spec?.note {
						Text(note)
							.font(.caption)
							.foregroundStyle(.secondary)
					}
				}
			}
		}
	}
}
