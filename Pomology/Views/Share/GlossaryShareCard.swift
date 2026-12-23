import SwiftUI

/// A glossary term: its first letter large, then the term and what it means.
struct GlossaryShareCard: View {
	let term: GlossaryTerm

	var body: some View {
		// A shorter top than other cards, to leave room for the definition.
		ShowcaseShareCard(title: term.term, artShare: 0.3) {
			Text(term.term.prefix(1).uppercased())
				.font(.system(size: 100, weight: .bold, design: .monospaced))
				.foregroundStyle(.black)
		} lines: {
			if let aka = term.aka {
				Text("Also known as \(aka)")
					.lineLimit(2)
			}
			Text(term.definition)
				.font(.system(.subheadline, design: .monospaced))
				.foregroundStyle(.white)
				.lineLimit(12)
				.minimumScaleFactor(0.7)
				.padding(.top, 8)
		}
	}
}
