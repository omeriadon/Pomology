import Foundation
import FuzzyMatch

/// Fuzzy search across a device's name, year, chip, model numbers, family and model identifier.
nonisolated enum DeviceSearch {
	private static let fuzzyMatcher = FuzzyMatcher(
		config: MatchConfig(
			minScore: 0.45,
			algorithm: .editDistance()
		)
	)

	/// Literal prefix/substring matching for short or numeric tokens (years, model numbers, chip numbers, identifiers)
	/// so "2024" doesn't match "2023" and "M4" doesn't match "M3".
	private static let exactMatcher = FuzzyMatcher(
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

	private struct Field {
		let value: String
		let weight: Double
	}

	private struct PreparedToken {
		let query: FuzzyQuery
		let isExact: Bool
	}

	/// Scores every matching device against `searchText`, or returns `nil` when the query is blank.
	static func scores(for devices: [Device], query searchText: String, in catalogue: Catalogue) -> [String: Double]? {
		let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !trimmed.isEmpty else { return nil }

		let rawTokens = trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
		let preparedTokens = rawTokens.map(prepare)
		let fullQuery = rawTokens.count > 1 ? prepare(trimmed) : nil

		var fuzzyBuffer = fuzzyMatcher.makeBuffer()
		var exactBuffer = exactMatcher.makeBuffer()
		var results: [String: Double] = [:]

		for device in devices {
			let fields = searchableFields(for: device, in: catalogue)
			guard let score = score(
				fields: fields,
				tokens: preparedTokens,
				fullQuery: fullQuery,
				fuzzyBuffer: &fuzzyBuffer,
				exactBuffer: &exactBuffer
			) else {
				continue
			}
			results[device.id] = score
		}

		return results
	}

	private static func prepare(_ text: String) -> PreparedToken {
		let isExact = text.count <= 2 || text.contains(where: \.isNumber)
		let matcher = isExact ? exactMatcher : fuzzyMatcher
		return PreparedToken(query: matcher.prepare(text), isExact: isExact)
	}

	private static func score(
		fields: [Field],
		tokens: [PreparedToken],
		fullQuery: PreparedToken?,
		fuzzyBuffer: inout ScoringBuffer,
		exactBuffer: inout ScoringBuffer
	) -> Double? {
		var total = 0.0
		for token in tokens {
			guard let best = bestFieldScore(
				for: token,
				in: fields,
				fuzzyBuffer: &fuzzyBuffer,
				exactBuffer: &exactBuffer
			) else {
				return nil
			}
			total += best
		}

		let average = total / Double(tokens.count)
		guard let fullQuery,
		      let fullScore = bestFieldScore(
		      	for: fullQuery,
		      	in: fields,
		      	fuzzyBuffer: &fuzzyBuffer,
		      	exactBuffer: &exactBuffer
		      )
		else {
			return average
		}
		return max(average, fullScore)
	}

	private static func bestFieldScore(
		for token: PreparedToken,
		in fields: [Field],
		fuzzyBuffer: inout ScoringBuffer,
		exactBuffer: inout ScoringBuffer
	) -> Double? {
		var best: Double?
		for field in fields {
			let match: ScoredMatch? = if token.isExact {
				exactMatcher.score(field.value, against: token.query, buffer: &exactBuffer)
			} else {
				fuzzyMatcher.score(field.value, against: token.query, buffer: &fuzzyBuffer)
			}
			if let match {
				let weighted = match.score * field.weight
				if best.map({ weighted > $0 }) ?? true {
					best = weighted
				}
			}
		}
		return best
	}

	private static func searchableFields(for device: Device, in catalogue: Catalogue) -> [Field] {
		var fields: [Field] = [Field(value: device.name, weight: 1.0)]

		if let category = device.deviceCategory {
			let familyTitle = category.familyTitle(device.family)
			fields.append(Field(value: familyTitle, weight: 0.95))
			if category.title != familyTitle {
				fields.append(Field(value: category.title, weight: 0.92))
			}
		} else {
			fields.append(Field(value: device.family, weight: 0.95))
		}

		if let chipName = device.chipID.flatMap({ catalogue.parts[$0]?.name }) {
			fields.append(Field(value: chipName, weight: 0.92))
		}
		if let coProcessorID = device.specs["coProcessor"]?.value.string,
		   let coProcessorName = catalogue.parts[coProcessorID]?.name
		{
			fields.append(Field(value: coProcessorName, weight: 0.92))
		}

		if let year = device.year {
			fields.append(Field(value: String(year), weight: 0.9))
		}

		for model in device.specs["modelNumbers"]?.value.strings ?? [] {
			fields.append(Field(value: model, weight: 0.9))
		}
		for chargingCase in device.chargingCases ?? [] {
			for model in chargingCase.specs["chargingCaseModelNumbers"]?.value.strings ?? [] {
				fields.append(Field(value: model, weight: 0.9))
			}
		}

		for identifier in device.specs["modelIdentifier"]?.value.strings ?? [] {
			fields.append(Field(value: identifier, weight: 0.9))
		}

		return fields
	}
}
