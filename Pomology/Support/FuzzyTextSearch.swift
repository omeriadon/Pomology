import Foundation
import FuzzyMatch

/// Shared fuzzy-text matcher used by global search, device search, per-screen searches and App Intents.
///
/// Matching rules are length- and type-aware to prevent noisy false positives:
/// - Subsequence and acronym matching are disabled everywhere so "neo" never matches "Single Tour" or "IMEI".
/// - Short tokens (≤ 3 chars) and tokens containing digits require exact word-boundary matching
///   so "A17" never matches "A16", "neo" never matches "iPhone", and "18" never matches "2018" or "18W".
/// - Alphabetic tokens of 4–6 chars allow 1 typo; 7+ chars allow up to 2 typos (on structured fields only).
/// - Long prose fields (summaries, definitions, Wikipedia excerpts, notes) require exact whole-word matches
///   and ignore bare 1–2 digit numbers (such as "18" in "18 hours" or "18 Feb").
nonisolated enum FuzzyTextSearch {
	/// 1 edit allowed for 4–6 character alphabetic words (no subsequence or acronym matching).
	static let typo1Matcher = FuzzyMatcher(
		config: MatchConfig(
			minScore: 0.6,
			algorithm: .editDistance(
				EditDistanceConfig(
					maxEditDistance: 1,
					longQueryMaxEditDistance: 1,
					acronymWeight: 0,
					isSubsequenceMatchingEnabled: false
				)
			)
		)
	)

	/// Up to 2 edits allowed for 7+ character alphabetic words (no subsequence or acronym matching).
	static let typo2Matcher = FuzzyMatcher(
		config: MatchConfig(
			minScore: 0.55,
			algorithm: .editDistance(
				EditDistanceConfig(
					maxEditDistance: 2,
					longQueryMaxEditDistance: 2,
					acronymWeight: 0,
					isSubsequenceMatchingEnabled: false
				)
			)
		)
	)

	/// Literal contiguous substring matching (0 edits, no subsequence, no acronym).
	static let exactMatcher = FuzzyMatcher(
		config: MatchConfig(
			minScore: 0.3,
			algorithm: .editDistance(
				EditDistanceConfig(
					maxEditDistance: 0,
					longQueryMaxEditDistance: 0,
					acronymWeight: 0,
					isSubsequenceMatchingEnabled: false
				)
			)
		)
	)

	enum FieldKind: Sendable {
		/// Short, structured values such as names, titles, chips, finishes, model numbers and specs.
		case structured
		/// Long free-form prose such as summaries, definitions, notes, `whatChanged` and Wikipedia excerpts.
		case prose
	}

	struct Buffers {
		var exact = exactMatcher.makeBuffer()
		var typo1 = typo1Matcher.makeBuffer()
		var typo2 = typo2Matcher.makeBuffer()
	}

	struct PreparedToken: Sendable {
		enum Mode: Sendable {
			case exact
			case typo1
			case typo2
		}

		let raw: String
		let folded: String
		let mode: Mode
		let exactQuery: FuzzyQuery
		let fuzzyQuery: FuzzyQuery
		let isPurelyNumeric: Bool
		let hasDigits: Bool
		let isShortNumeric: Bool

		init(_ text: String) {
			raw = text
			folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
			hasDigits = text.contains(where: \.isNumber)
			isPurelyNumeric = !text.isEmpty && text.allSatisfy(\.isNumber)
			isShortNumeric = isPurelyNumeric && text.count <= 2
			exactQuery = exactMatcher.prepare(text)

			if hasDigits || text.count <= 3 {
				mode = .exact
				fuzzyQuery = exactQuery
			} else if text.count <= 6 {
				mode = .typo1
				fuzzyQuery = typo1Matcher.prepare(text)
			} else {
				mode = .typo2
				fuzzyQuery = typo2Matcher.prepare(text)
			}
		}

		func score(in field: String, kind: FieldKind, buffers: inout Buffers) -> Double? {
			guard !field.isEmpty else { return nil }

			switch kind {
				case .prose:
					// Bare 1–2 digit numbers like "18" appear incidentally in prose ("18 hours", "18 Feb").
					if isShortNumeric { return nil }
					guard Self.containsBoundaryMatch(
						foldedToken: folded,
						in: field,
						requireEndBoundary: true,
						disallowTrailingDigit: hasDigits
					) else {
						return nil
					}
					return exactMatcher.score(field, against: exactQuery, buffer: &buffers.exact)?.score ?? 0.65

				case .structured:
					let rawScore: Double?
					switch mode {
						case .exact:
							let requireEnd = isPurelyNumeric
							let disallowTrailingDigit = hasDigits && raw.last?.isNumber == true && raw.count <= 3
							guard Self.containsBoundaryMatch(
								foldedToken: folded,
								in: field,
								requireEndBoundary: requireEnd,
								disallowTrailingDigit: disallowTrailingDigit
							) else {
								return nil
							}
							rawScore = exactMatcher.score(field, against: exactQuery, buffer: &buffers.exact)?.score ?? 0.75

						case .typo1:
							rawScore = typo1Matcher.score(field, against: fuzzyQuery, buffer: &buffers.typo1)?.score

						case .typo2:
							rawScore = typo2Matcher.score(field, against: fuzzyQuery, buffer: &buffers.typo2)?.score
					}
					guard let rawScore else { return nil }
					// Length-normalise (BM25-style) so matching 50% of a short title ("M4 Max")
					// outranks matching 10% of a long title ("MacBook Pro (14-inch, M4 Max)").
					let coverage = min(1.0, Double(raw.count) / Double(max(field.count, 1)))
					return rawScore * (0.80 + 0.20 * coverage)
			}
		}

		/// Checks that `foldedToken` occurs in `field` starting on a word boundary, and optionally ending on one.
		private static func containsBoundaryMatch(
			foldedToken: String,
			in field: String,
			requireEndBoundary: Bool,
			disallowTrailingDigit: Bool
		) -> Bool {
			let foldedField = field.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
			var searchStart = foldedField.startIndex
			while searchStart < foldedField.endIndex,
			      let range = foldedField.range(of: foldedToken, range: searchStart ..< foldedField.endIndex)
			{
				let startOK: Bool
				if range.lowerBound == foldedField.startIndex {
					startOK = true
				} else {
					let prev = foldedField[foldedField.index(before: range.lowerBound)]
					startOK = !isWordChar(prev) && !(requireEndBoundary && prev == "-")
				}

				if startOK {
					let endOK: Bool
					if range.upperBound == foldedField.endIndex {
						endOK = true
					} else {
						let next = foldedField[range.upperBound]
						if requireEndBoundary {
							endOK = !isWordChar(next) && next != "-"
						} else if disallowTrailingDigit {
							endOK = !next.isNumber
						} else {
							endOK = true
						}
					}
					if endOK { return true }
				}

				searchStart = foldedField.index(after: range.lowerBound)
			}
			return false
		}

		private static func isWordChar(_ character: Character) -> Bool {
			character.isLetter || character.isNumber
		}
	}

	struct PreparedQuery: Sendable {
		let tokens: [PreparedToken]
		let fullQuery: PreparedToken?
		/// Multi-token query with whitespace removed (e.g. "wwdc 26" → "wwdc26", "air pods" → "airpods")
		/// so spaced queries still match compound titles without weakening per-token boundaries.
		let collapsedFullQuery: PreparedToken?

		init?(_ raw: String) {
			let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
			guard !trimmed.isEmpty else { return nil }
			let rawTokens = trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
			guard !rawTokens.isEmpty else { return nil }
			tokens = rawTokens.map(PreparedToken.init)
			fullQuery = rawTokens.count > 1 ? PreparedToken(trimmed) : nil
			collapsedFullQuery = rawTokens.count > 1 ? PreparedToken(rawTokens.joined()) : nil
		}

		/// Returns a relevance score when every token matches at least one field, or `nil` otherwise.
		func score(fields: [String], kind: FieldKind = .structured) -> Double? {
			var buffers = Buffers()
			return score(fields: fields, kind: kind, buffers: &buffers)
		}

		func score(fields: [String], kind: FieldKind = .structured, buffers: inout Buffers) -> Double? {
			var collapsedBest: Double?
			if kind == .structured, let collapsed = collapsedFullQuery {
				collapsedBest = bestScore(for: collapsed, in: fields, kind: kind, buffers: &buffers)
			}
			var total = 0.0
			var allMatched = true
			for token in tokens {
				if let best = bestScore(for: token, in: fields, kind: kind, buffers: &buffers) {
					total += best
				} else {
					allMatched = false
					break
				}
			}
			var direct: Double?
			if allMatched {
				let average = total / Double(tokens.count)
				if let fullQuery,
				   let fullScore = bestScore(for: fullQuery, in: fields, kind: kind, buffers: &buffers)
				{
					direct = max(average, fullScore)
				} else {
					direct = average
				}
			}
			switch (direct, collapsedBest) {
				case let (d?, c?): return max(d, c)
				case let (d?, nil): return d
				case let (nil, c?): return c
				case (nil, nil): return nil
			}
		}

		private func bestScore(
			for token: PreparedToken,
			in fields: [String],
			kind: FieldKind,
			buffers: inout Buffers
		) -> Double? {
			var best: Double?
			for field in fields where !field.isEmpty {
				if let score = token.score(in: field, kind: kind, buffers: &buffers),
				   best.map({ score > $0 }) ?? true
				{
					best = score
				}
			}
			return best
		}
	}

	/// Whether all tokens in `query` match at least one of `fields`. Returns `false` when `query` is blank.
	static func matches(_ fields: [String], query: String, kind: FieldKind = .structured) -> Bool {
		guard let prepared = PreparedQuery(query) else { return false }
		return prepared.score(fields: fields, kind: kind) != nil
	}

	/// Filters `items` in their existing order. Returns `items` unchanged when `query` is blank.
	static func filter<Item>(
		_ items: [Item],
		query: String,
		kind: FieldKind = .structured,
		fields: (Item) -> [String]
	) -> [Item] {
		guard let prepared = PreparedQuery(query) else { return items }
		var buffers = Buffers()
		return items.filter { item in
			prepared.score(fields: fields(item), kind: kind, buffers: &buffers) != nil
		}
	}

	/// Filters and sorts `items` by relevance score (highest first). Returns `items` unchanged when `query` is blank.
	static func rank<Item>(
		_ items: [Item],
		query: String,
		kind: FieldKind = .structured,
		fields: (Item) -> [String]
	) -> [Item] {
		guard let prepared = PreparedQuery(query) else { return items }
		var buffers = Buffers()
		return items
			.compactMap { item -> (item: Item, score: Double)? in
				guard let score = prepared.score(fields: fields(item), kind: kind, buffers: &buffers) else {
					return nil
				}
				return (item, score)
			}
			.sorted { $0.score > $1.score }
			.map(\.item)
	}
}
