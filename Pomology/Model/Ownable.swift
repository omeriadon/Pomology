import Foundation

/// Something that can be bookmarked, and owned in a colour.
nonisolated protocol Ownable {
	var id: String { get }
	/// What you choose between to say you own it. Never empty.
	var colours: [Finish] { get }
	/// Whether you can own more than one colour of it at once.
	var ownsSeveralColours: Bool { get }
}

nonisolated extension Finish {
	/// Stands for the only look of something the catalogue lists no colours for.
	static let standard = Finish(id: "standard", name: "Standard", frame: nil, back: nil)
}

nonisolated extension Device: Ownable {
	var colours: [Finish] { finishes.isEmpty ? [.standard] : finishes }
	var ownsSeveralColours: Bool { false }
}

nonisolated extension Part: Ownable {
	/// A band family's colours are the chart's bands, then the ones only Apple's store lists.
	var colours: [Finish] {
		let charted = chart?.bands.map { colour(of: $0) } ?? []
		let all = charted + (chart == nil ? finishes ?? [] : storeOnlyFinishes)
		return all.isEmpty ? [.standard] : all
	}

	/// People have drawers full of bands, so each colour is owned on its own.
	var ownsSeveralColours: Bool { type == .band }

	var isAccessory: Bool { Kind.accessoryKinds.contains(type.sidebarKind) }

	/// Some families repeat a colour's name, so the line and release tell them apart.
	func colour(of band: ChartBand) -> Finish {
		let name = [band.name, band.subtitle, band.release].compactMap(\.self).joined(separator: ", ")
		return Finish(id: band.id, name: name, frame: nil, back: nil)
	}

	/// Every band in a family: the chart's, then the ones only Apple's store lists.
	var bands: [Band] {
		let charted = chart?.bands.map { Band(part: self, colour: colour(of: $0), card: $0) } ?? []
		return charted + storeOnlyFinishes.map { Band(part: self, colour: $0, card: nil) }
	}
}

/// One band: a family in one colour. It's what gets bookmarked and owned, never the family as a whole.
nonisolated struct Band: Identifiable, Hashable {
	let part: Part
	let colour: Finish
	/// Its card on the chart. `nil` when only Apple's store lists it.
	let card: ChartBand?

	/// Also what a bookmark is saved under.
	var id: String { "\(part.id)/\(colour.id)" }
	var route: Route { .band(family: part.id, colour: colour.id) }
	var name: String { card?.name ?? colour.name }
	var image: String? {
		if let card { card.image } else { part.images?.first { $0.finish == colour.name }?.asset }
	}
}

extension Catalogue {
	/// One band, by its colour and its family.
	nonisolated func band(_ colour: String, in family: String) -> Band? {
		parts[family]?.bands.first { $0.colour.id == colour }
	}
}
