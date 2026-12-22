import SwiftUI

/// Every glossary term, A to Z. Tap one to open its own page with its definition.
struct GlossaryView: View {
	@Environment(\.catalogue) private var catalogue
	@State private var query = ""

	private var tokens: [String] { query.split(separator: " ").map(String.init) }

	/// The pages with only the terms that match the search.
	private var pages: [GlossaryPage] {
		guard !tokens.isEmpty else { return catalogue.glossary }
		return catalogue.glossary.compactMap { page in
			let terms = FuzzyTextSearch.filter(page.terms, query: query) { term in
				[term.term, term.aka ?? "", term.definition]
			}
			return terms.isEmpty ? nil : GlossaryPage(id: page.id, letter: page.letter, terms: terms)
		}
	}

	var body: some View {
		let pages = pages
		List {
			ForEach(pages) { page in
				Section {
					ForEach(page.terms) { term in
						RouteLink(route: .glossaryTerm(term.id)) {
							GlossaryRow(term: term, showsDefinition: !tokens.isEmpty)
						}
					}
				} header: {
					Text(page.letter)
						.font(.headline)
						.accessibilityAddTraits(.isHeader)
				}
				.sectionIndexLabel(page.letter)
			}
			if tokens.isEmpty, !pages.isEmpty {
				Text("\(catalogue.glossary.reduce(0) { $0 + $1.terms.count }) terms")
					.font(.footnote)
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity)
					.listRowBackground(Color.clear)
			}
		}
		.listStyle(.inset)
		.scrollEdgeEffectStyle(.soft, for: .all)
		#if os(iOS)
			.listSectionIndexVisibility(tokens.isEmpty ? .visible : .hidden)
		#endif
			.overlay {
				if pages.isEmpty {
					if catalogue.glossary.isEmpty {
						ContentUnavailableView("No Glossary Yet", systemImage: "character.book.closed")
					} else {
						ContentUnavailableView.search(text: query)
					}
				}
			}
			.searchable(text: $query, prompt: Text("Search terms"))
			.commandsSearchFocus()
			.requiresCatalogue(["glossary"], title: "Glossary")
			.toolbarTitleView("Glossary")
	}
}

private struct GlossaryRow: View {
	@Environment(\.replacesDetail) private var replacesDetail
	let term: GlossaryTerm
	/// Searches show the start of each definition, so a match reads as an answer.
	let showsDefinition: Bool

	var body: some View {
		HStack(spacing: 12) {
			VStack(alignment: .leading, spacing: 6) {
				Text(term.term)
					.font(.system(.headline, design: .serif))
					.foregroundStyle(.primary)
				if showsDefinition {
					Text(term.definition)
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.lineLimit(2)
				}
			}
			.frame(maxWidth: .infinity, alignment: .leading)
			if replacesDetail {
				Image(systemName: "chevron.right")
					.font(.footnote.weight(.semibold))
					.foregroundStyle(.tertiary)
					.accessibilityHidden(true)
			}
		}
		.contentShape(Rectangle())
	}
}
