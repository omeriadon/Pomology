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
}
