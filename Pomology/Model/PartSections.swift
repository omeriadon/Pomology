import Foundation

/// Some of a list's parts under one heading.
nonisolated struct PartSection: Identifiable, Hashable, Sendable {
	let title: String
	let parts: [Part]

	var id: String { title }
}

extension Part {
	/// The kinds of input device, for picking which to show. The catalogue has no field for it, so this goes by name.
	nonisolated enum InputKind: String, CaseIterable, Identifiable, Sendable {
		case keyboard, mouse, trackpad

		var id: Self { self }

		var title: String {
			switch self {
				case .keyboard: String(localized: "Keyboards")
				case .mouse: String(localized: "Mice")
				case .trackpad: String(localized: "Trackpads")
			}
		}
	}

	var inputKind: InputKind {
		if type == .keyboard || name.contains("Keyboard") { return .keyboard }
		return name.contains("Trackpad") ? .trackpad : .mouse
	}

	/// The kinds of charger and cable, in the order their list shows them. The catalogue has no field for it, so this
	/// goes by name.
	nonisolated enum ChargerKind: String, CaseIterable, Identifiable, Sendable {
		case powerAdapter, cable, magSafe, watch

		var id: Self { self }

		var title: String {
			switch self {
				case .powerAdapter: String(localized: "Power Adapters")
				case .cable: String(localized: "Cables")
				case .magSafe: String(localized: "MagSafe")
				case .watch: String(localized: "Apple Watch Chargers")
			}
		}
	}

	var chargerKind: ChargerKind {
		if name.hasPrefix("Apple Watch") { return .watch }
		// The wallets and battery packs for iPhone are MagSafe accessories too.
		if name.hasPrefix("MagSafe") || name.hasPrefix("iPhone") { return .magSafe }
		if name.contains("Converter") || (name.contains("Adapter") && !name.contains("Cable")) { return .powerAdapter }
		return .cable
	}

	/// The headings of the Legacy list, in order. They're the values `family` can have in the data.
	static let legacyFamilies = [
		"Apple I & Apple II", "Apple III & Lisa", "Macintosh", "Power Macintosh", "PowerBook",
		"Newton", "AirPort", "Displays", "Printers", "Other",
	]
}

extension Catalogue {
	/// How a sidebar item's parts are split up: by the year they went on sale, newest first. Chargers and cables are split by what
	/// they are, and legacy machines by family. Keyboards, mice and trackpads share one item, and `inputs` narrows it to some of
	/// them, as `chargers` does for chargers and cables. Empty shows them all.
	func partSections(for kind: Part.Kind, inputs: Set<Part.InputKind> = [], chargers: Set<Part.ChargerKind> = []) -> [PartSection] {
		func newestFirst(_ parts: [Part]) -> [Part] {
			parts.sorted { ($0.released ?? "", $0.name) > ($1.released ?? "", $1.name) }
		}
		var parts: [Part]
		switch kind {
			case .band:
				// Keeps the chart's order, which groups them by maker.
				let bands = self.parts(.band)
				return bands.isEmpty ? [] : [PartSection(title: kind.title, parts: bands)]
			case .charger:
				let shown = self.parts(.charger).filter { chargers.isEmpty || chargers.contains($0.chargerKind) }
				let kinds = Dictionary(grouping: shown) { $0.chargerKind }
				return Part.ChargerKind.allCases.compactMap { group in
					kinds[group].map { PartSection(title: group.title, parts: newestFirst($0)) }
				}
			case .legacy:
				let families = Dictionary(grouping: self.parts(.legacy)) { part in
					part.family.flatMap { Part.legacyFamilies.firstIndex(of: $0) } ?? Part.legacyFamilies.count
				}
				return families.keys.sorted().map { index in
					let name = Part.legacyFamilies.indices.contains(index) ? Part.legacyFamilies[index] : "Unknown Family"
					return PartSection(title: CatalogueTranslation.text(name), parts: newestFirst(families[index] ?? []))
				}
			case .keyboard, .accessory:
				parts = self.parts(.keyboard) + self.parts(.accessory)
				if !inputs.isEmpty { parts = parts.filter { inputs.contains($0.inputKind) } }
			default:
				parts = self.parts(kind)
		}
		let years = Dictionary(grouping: parts) { $0.year }
		let known = years.keys.compactMap(\.self).sorted(by: >).map { PartSection(title: String($0), parts: newestFirst(years[$0] ?? [])) }
		let unknown = years[nil].map { [PartSection(title: "Unknown Year", parts: newestFirst($0))] } ?? []
		return known + unknown
	}

	/// A sidebar item's parts, in the order its list shows them.
	func listedParts(_ kind: Part.Kind) -> [Part] {
		partSections(for: kind).flatMap(\.parts)
	}
}
