import SwiftUI

/// One glossary term on its own page: its name, any other name it goes by, and what it means.
struct GlossaryTermView: View {
	let term: GlossaryTerm

	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 14) {
				Text(term.term)
					.font(.system(.largeTitle, weight: .bold))
					.accessibilityAddTraits(.isHeader)
				if let aka = term.aka {
					Text("Also known as \(aka)")
						.font(.subheadline)
						.foregroundStyle(.secondary)
				}
				Text(term.definition)
					.font(.body)
					.textSelection(.enabled)
			}
			.frame(maxWidth: .infinity, alignment: .leading)
			.padding()
		}
		.shareCardToolbar(.glossaryTerm(term.id), title: term.term) {
			GlossaryShareCard(term: term)
		}
	}
}
