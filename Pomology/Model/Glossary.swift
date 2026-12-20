import Foundation

/// One term of the glossary, with its definition in plain language.
nonisolated struct GlossaryTerm: Decodable, Hashable, Identifiable, Sendable {
	let term: String
	/// Another name for it, when it has a well-known one.
	let aka: String?
	let definition: String

	var id: String { term }
}

/// The order glossary terms come up as the word of the day, from `Data/Glossary/word-of-the-day.json`.
nonisolated struct WordOfTheDay: Decodable, Hashable, Sendable {
	/// The first day, as `2026-12-20`. Each later day takes the next term, wrapping round the list.
	let start: String
	/// Term names, each once. A name with no term in the glossary is skipped.
	let terms: [String]
}

/// The glossary terms under one heading, from `Data/Glossary`.
nonisolated struct GlossaryPage: Decodable, Hashable, Identifiable, Sendable {
	let id: String
	/// A capital letter, or `#` for terms that start with a digit.
	let letter: String
	let terms: [GlossaryTerm]
}
