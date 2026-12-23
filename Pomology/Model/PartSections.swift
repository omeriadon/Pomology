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
}

extension Catalogue {
	/// How a sidebar item's parts are split up: by the year they went on sale, newest first. Keyboards, mice and trackpads share one item,
	/// and `inputs` narrows it to some of them. Empty shows them all.
	func partSections(for kind: Part.Kind, inputs: Set<Part.InputKind> = []) -> [PartSection] {
		func newestFirst(_ parts: [Part]) -> [Part] {
			parts.sorted { ($0.released ?? "", $0.name) > ($1.released ?? "", $1.name) }
		}
		var parts: [Part]
		switch kind {
			case .band:
				// Keeps the chart's order, which groups them by maker.
				let bands = self.parts(.band)
				return bands.isEmpty ? [] : [PartSection(title: kind.title, parts: bands)]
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
