import SwiftUI

/// Every glossary term, A to Z. Tap one to open its definition in place, which works at any width.
struct GlossaryView: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@State private var query = ""
	@State private var opened: Set<String> = []

	private var tokens: [String] { query.split(separator: " ").map(String.init) }

	/// The pages with only the terms that match every word of the search.
	private var pages: [GlossaryPage] {
		guard !tokens.isEmpty else { return catalogue.glossary }
		return catalogue.glossary.compactMap { page in
			let terms = page.terms.filter { term in
				let text = [term.term, term.aka ?? "", term.definition].joined(separator: " ")
				return tokens.allSatisfy { text.localizedStandardContains($0) }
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
						GlossaryRow(term: term, isOpen: isOpen(term), toggle: { toggle(term) })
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
			.requiresCatalogue(["glossary"], title: "Glossary")
			.toolbarTitleView("Glossary")
	}

	/// While searching, every match shows its definition, so a search reads as an answer.
	private func isOpen(_ term: GlossaryTerm) -> Bool {
		!tokens.isEmpty || opened.contains(term.id)
	}

	private func toggle(_ term: GlossaryTerm) {
		withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) {
			if opened.contains(term.id) { opened.remove(term.id) } else { opened.insert(term.id) }
		}
	}
}

private struct GlossaryRow: View {
	let term: GlossaryTerm
	let isOpen: Bool
	let toggle: () -> Void

	var body: some View {
		Button(action: toggle) {
			VStack(alignment: .leading, spacing: 6) {
				HStack(alignment: .firstTextBaseline) {
					Text(term.term)
						.font(.headline)
						.foregroundStyle(.primary)
					Spacer(minLength: 8)
					Image(systemName: "chevron.down")
						.font(.footnote.weight(.semibold))
						.foregroundStyle(.tertiary)
						.rotationEffect(.degrees(isOpen ? 180 : 0))
						.accessibilityHidden(true)
				}
				if let aka = term.aka, isOpen {
					Text("Also known as \(aka)")
						.font(.subheadline)
						.foregroundStyle(.secondary)
				}
				if isOpen {
					Text(term.definition)
						.font(.body)
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.leading)
						.fixedSize(horizontal: false, vertical: true)
				}
			}
			.frame(maxWidth: .infinity, alignment: .leading)
			.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
		.accessibilityValue(isOpen ? "Expanded" : "Collapsed")
		.accessibilityHint(isOpen ? "Hides the definition" : "Shows the definition")
	}
}
