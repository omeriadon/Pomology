import Foundation

/// The ABS's Consumer Price Index for Australia, from `Reference/cpi-au.json`. Every figure in the file is copied from the ABS.
nonisolated struct ConsumerPrices: Decodable, Sendable {
	struct Series: Decodable, Sendable {
		let series: String
		let basis: String
		let source: URL
		let file: String
		/// By month, such as `2025-09`. A quarterly series is keyed by the quarter's last month.
		let values: [String: Double]
	}

	struct Conversion: Decodable, Sendable {
		let factor: Double
		let from: String
		let to: String
		let source: URL
		let file: String
	}

	/// One index number, and where it came from.
	struct Reading: Sendable {
		/// On the current base, September 2025 = 100.
		let index: Double
		/// The month, or the quarter's last month, it's for, such as `2025-09`.
		let period: String
		/// What the ABS published, when the number was converted to the current base.
		let published: Double?
		let isQuarterly: Bool
	}

	let title: String
	let publisher: String
	let source: URL
	/// The day the figures were last checked against the ABS, as `yyyy-MM-dd`.
	let checked: String
	let note: String
	let quarterly: Series
	let monthly: Series
	let conversion: Conversion

	static let bundled: ConsumerPrices? = {
		guard let resources = Bundle.main.resourceURL,
		      let files = FileManager.default.enumerator(at: resources, includingPropertiesForKeys: nil),
		      let file = files.compactMap({ $0 as? URL }).first(where: { $0.lastPathComponent == "cpi-au.json" }),
		      let data = try? Data(contentsOf: file)
		else { return nil }
		return try? JSONDecoder().decode(ConsumerPrices.self, from: data)
	}()

	/// The index for the month a price was set. Up to September 2025 it's the quarter's figure, on the old base converted
	/// with the ABS's own factor. After that it's the month's.
	func reading(year: Int, month: Int) -> Reading? {
		if year * 12 + month <= 2025 * 12 + 9 {
			let quarterEnd = (month - 1) / 3 * 3 + 3
			let key = String(format: "%04d-%02d", year, quarterEnd)
			guard let published = quarterly.values[key] else { return nil }
			return Reading(index: published * conversion.factor, period: key, published: published, isQuarterly: true)
		}
		let key = String(format: "%04d-%02d", year, month)
		guard let value = monthly.values[key] else { return nil }
		return Reading(index: value, period: key, published: nil, isQuarterly: false)
	}

	/// The newest month the ABS has published.
	var latest: Reading? {
		guard let key = monthly.values.keys.max(), let value = monthly.values[key] else { return nil }
		return Reading(index: value, period: key, published: nil, isQuarterly: false)
	}
}
