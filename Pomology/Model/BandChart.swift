import Foundation

/// Who made a band family.
nonisolated enum BandMaker: String, Decodable, CaseIterable, Identifiable, Sendable {
	case apple, nike, hermes

	var id: Self { self }

	var title: String {
		switch self {
			case .apple: String(localized: "Apple")
			case .nike: String(localized: "Nike")
			case .hermes: String(localized: "Hermès")
		}
	}

	/// Apple's logo is a system symbol, so only the partners need artwork.
	var logo: String? {
		switch self {
			case .apple: nil
			case .nike: "Logos/Nike"
			case .hermes: "Logos/Hermes"
		}
	}
}

/// A band family as the Bandbreite chart shows it. `nil` means the chart doesn't say.
nonisolated struct BandChart: Decodable, Hashable, Sendable {
	/// Where the family comes on the chart, in reading order.
	let order: Int
	let maker: BandMaker
	let section: String?
	let wordmark: String?
	let description: String
	let notes: [String]
	let caseSizes: [Int]?
	let bands: [ChartBand]
}

/// One band on the chart.
nonisolated struct ChartBand: Decodable, Hashable, Identifiable, Sendable {
	let id: String
	let name: String
	let subtitle: String?
	let season: String?
	let year: Int?
	let models: [String]?
	/// Set instead of model numbers when the band comes in several lengths.
	let sizeCount: Int?
	/// The sizes on this band's own card, when it has fewer than its family.
	let caseSizes: [Int]?
	let symbols: [String]
	let award: String?
	/// Hex colours of the dots on the card. The chart doesn't say what they mean.
	let dotColours: [String]?
	let carbonNeutral: Bool?
	let hermesStoreOnly: Bool?
	/// `nil` when the chart only draws a placeholder.
	let image: String?
	/// The part's finish for the same colour, which this band replaces.
	let storeFinish: String?
	let page: BandbreitePage?
	/// `nil` when no copy of Apple's Australian store lists the band.
	let australianPrice: AustralianPrice?

	struct AustralianPrice: Decodable, Hashable, Sendable {
		let amount: Double
	}

	/// The price in `region`, or the US price, marked as one, when there's no Australian price.
	func price(in region: Region) -> String? {
		if region == .australia, let australianPrice {
			return region.currencyPrefix + australianPrice.amount.formatted(.number.precision(.fractionLength(0 ... 2)))
		}
		return page?.price.map { Region.unitedStates.currencyPrefix + $0.replacing(" $", with: "") }
	}

	var release: String? {
		guard let season, let year else { return nil }
		return "\(season == "Fall" ? "Autumn" : season) \(year)"
	}
}

nonisolated struct BandbreitePage: Decodable, Hashable, Sendable {
	let url: URL
	let name: String
	let family: String
	let gallery: [URL]
	let galleryAlt: [String]
	let caseSizes: [Int]?
	let introduced: String?
	let colorGroup: String?
	let fit: String?
	let material: String?
	let price: String?
	let description: String?
	let discontinued: Bool?
	let modelNumbers: [String: String]
	let additionalDetails: [String: String]
}

extension Part {
	/// Colours Apple's store lists that the chart doesn't have.
	nonisolated var storeOnlyFinishes: [Finish] {
		let shown = Set(chart?.bands.compactMap(\.storeFinish) ?? [])
		return (finishes ?? []).filter { !shown.contains($0.id) }
	}

	/// How many colours a band family has, from the chart and the store together.
	nonisolated var bandCount: Int {
		(chart?.bands.count ?? 0) + storeOnlyFinishes.count
	}
}
