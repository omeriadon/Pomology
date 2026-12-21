import Foundation

/// Fuzzy search across a device's name, year, chip, model numbers, family and model identifier.
nonisolated enum DeviceSearch {
	private struct Field {
		let value: String
		let weight: Double
	}

	/// Scores every matching device against `searchText`, or returns `nil` when the query is blank.
	static func scores(for devices: [Device], query searchText: String, in catalogue: Catalogue) -> [String: Double]? {
		guard let plan = FuzzyTextSearch.PreparedQuery(searchText) else { return nil }

		var buffers = FuzzyTextSearch.Buffers()
		var results: [String: Double] = [:]

		for device in devices {
			let fields = searchableFields(for: device, in: catalogue)
			guard let score = score(fields: fields, plan: plan, buffers: &buffers) else {
				continue
			}
			results[device.id] = score
		}

		return results
	}

	private static func score(
		fields: [Field],
		plan: FuzzyTextSearch.PreparedQuery,
		buffers: inout FuzzyTextSearch.Buffers
	) -> Double? {
		var total = 0.0
		for token in plan.tokens {
			guard let best = bestFieldScore(for: token, in: fields, buffers: &buffers) else {
				return nil
			}
			total += best
		}

		let average = total / Double(plan.tokens.count)
		guard let fullQuery = plan.fullQuery,
		      let fullScore = bestFieldScore(for: fullQuery, in: fields, buffers: &buffers)
		else {
			return average
		}
		return max(average, fullScore)
	}

	private static func bestFieldScore(
		for token: FuzzyTextSearch.PreparedToken,
		in fields: [Field],
		buffers: inout FuzzyTextSearch.Buffers
	) -> Double? {
		var best: Double?
		for field in fields {
			if let rawScore = token.score(in: field.value, kind: .structured, buffers: &buffers) {
				let weighted = rawScore * field.weight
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
