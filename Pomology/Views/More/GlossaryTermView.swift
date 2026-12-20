import SwiftUI

/// One glossary term on its own page: its name, any other name it goes by, and what it means.
struct GlossaryTermView: View {
	let term: GlossaryTerm

	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 14) {
				Text(term.term)
					.fontDesign(.serif)
					.font(.system(.largeTitle, design: .serif, weight: .bold))
					.accessibilityAddTraits(.isHeader)
				if let aka = term.aka {
					Text("Also known as \(aka)")
						.font(.subheadline)
						.foregroundStyle(.secondary)
				}
				Text(term.definition)
					.fontDesign(.serif)
					.font(.body)
					.textSelection(.enabled)
			}
			.frame(maxWidth: .infinity, alignment: .leading)
			.padding()
		}
		.toolbarTitleView(term.term)
		.shareLinkToolbar(.glossaryTerm(term.id), title: term.term)
	}
}
