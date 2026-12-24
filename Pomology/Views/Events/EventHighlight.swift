import SwiftUI

struct EventHighlight: View {
	let symbol: String
	let title: String
	let detail: String?

	var body: some View {
		HStack(alignment: .top, spacing: 14) {
			Image(systemName: symbol)
				.font(.title2)
				.foregroundStyle(.tint)
				.frame(width: 36)
				.accessibilityHidden(true)
			VStack(alignment: .leading, spacing: 3) {
				Text(title).font(.headline)
				if let detail {
					Text(detail).foregroundStyle(.secondary)
				}
			}
			Spacer(minLength: 0)
		}
		.contentShape(.rect)
		.accessibilityElement(children: .combine)
	}
}

/// Highlights with dividers between them. Holding one offers its source.
struct EventHighlightList: View {
	let highlights: [PastEvent.Highlight]
	let sources: [String: Source]

	var body: some View {
		VStack(alignment: .leading, spacing: 0) {
			ForEach(Array(highlights.enumerated()), id: \.element) { index, highlight in
				if index > 0 { Divider() }
				EventHighlight(symbol: highlight.symbol, title: highlight.title, detail: highlight.description)
					.padding(.vertical, 10)
					.contextMenu { SourceLink(source: highlight.evidence.first.flatMap { sources[$0.source] }) }
			}
		}
	}
}
