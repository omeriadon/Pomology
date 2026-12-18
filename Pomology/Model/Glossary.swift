import Foundation

/// One term of the glossary, with its definition in plain language.
nonisolated struct GlossaryTerm: Decodable, Hashable, Identifiable, Sendable {
	let term: String
	/// Another name for it, when it has a well-known one.
	let aka: String?
	let definition: String

	var id: String { term }
}

/// The glossary terms under one heading, from `Data/Glossary`.
nonisolated struct GlossaryPage: Decodable, Hashable, Identifiable, Sendable {
	let id: String
	/// A capital letter, or `#` for terms that start with a digit.
	let letter: String
	let terms: [GlossaryTerm]
}
