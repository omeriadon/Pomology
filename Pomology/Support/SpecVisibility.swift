import Defaults
import SwiftUI

/// Which set of specs appears by default across device pages, tables and comparisons.
nonisolated enum SpecVisibilityMode: String, CaseIterable, Identifiable, Defaults.Serializable, Sendable {
	case simple, advanced, custom

	var id: Self { self }

	var title: String {
		switch self {
			case .simple: String(localized: "Simple")
			case .advanced: String(localized: "Advanced")
			case .custom: String(localized: "Custom")
		}
	}
}

/// Resolves whether each spec property is visible from the active preset (`Simple`, `Advanced` or `Custom`)
/// while preserving saved custom edits when switching away and back.
nonisolated struct SpecVisibility: Equatable, Sendable {
	/// Properties that are never shown as spec rows anywhere (shown in the status popover, used only for
	/// internal drawing geometry, or merged into unified rows like Chips).
	static let alwaysHiddenKeys: Set<String> = [
		"announced",
		"released",
		"discontinued",
		"launchOS",
		"latestOS",
		"serviceStatus",
		"productAnnounced",
		"productReleased",
		"productDiscontinued",
		"bodyCornerProfile",
		"bezelTop",
		"bezelBottom",
		"bezelLeft",
		"bezelRight",
		"screenCornerRadius",
		"screenCornerProfile",
		"coProcessor",
		"modem",
		"wirelessChip",
		"ultraWidebandChip",
		"magSafe",
		"macro",
		"lidar",
	]

	static func isAlwaysHidden(_ property: Property) -> Bool {
		alwaysHiddenKeys.contains(property.key)
	}

	var mode: SpecVisibilityMode
	var customBaseIsAdvanced: Bool
	var shownSpecs: Set<String>
	var hiddenSpecs: Set<String>
	var sectionOrder: [String]

	static var current: SpecVisibility {
		SpecVisibility(
			mode: Defaults[.specVisibilityMode],
			customBaseIsAdvanced: Defaults[.customSpecsBaseAdvanced],
			shownSpecs: Defaults[.shownSpecs],
			hiddenSpecs: Defaults[.hiddenSpecs],
			sectionOrder: Defaults[.sectionOrder]
		)
	}

	var showsAdvanced: Bool {
		mode == .advanced
	}

	/// Whether `property` is shown by default under the current mode.
	func isVisible(_ property: Property) -> Bool {
		guard !Self.isAlwaysHidden(property) else { return false }
		switch mode {
			case .simple:
				return property.level == .simple
			case .advanced:
				return true
			case .custom:
				return isCustomVisible(property)
		}
	}

	/// Whether `property` is visible in Custom mode, regardless of which mode is currently selected.
	func isCustomVisible(_ property: Property) -> Bool {
		guard !Self.isAlwaysHidden(property) else { return false }
		if hiddenSpecs.contains(property.key) { return false }
		if shownSpecs.contains(property.key) { return true }
		return customBaseIsAdvanced || property.level == .simple
	}

	/// Whether `property` differs from the custom base preset while in Custom mode.
	func isCustomised(_ property: Property) -> Bool {
		guard mode == .custom else { return false }
		let baseVisible = customBaseIsAdvanced || property.level == .simple
		return isCustomVisible(property) != baseVisible
	}

	/// Whether any per-property custom overrides are saved.
	var hasCustomOverrides: Bool {
		!hiddenSpecs.isEmpty || !shownSpecs.isEmpty
	}

	/// Whether `property` is explicitly hidden by the user in Custom mode.
	func isExplicitlyHidden(_ property: Property) -> Bool {
		mode == .custom && hiddenSpecs.contains(property.key)
	}

	/// Whether at least one property in `properties` is visible under the current mode.
	func hasVisibleSpecs(in properties: [Property]) -> Bool {
		properties.contains { isVisible($0) }
	}

	/// Orders `sections` according to `sectionOrder`, keeping any unlisted sections in their original order.
	func orderedSections(from sections: [PropertySection]) -> [PropertySection] {
		guard !sectionOrder.isEmpty else { return sections }
		let byID = Dictionary(uniqueKeysWithValues: sections.map { ($0.id, $0) })
		var result: [PropertySection] = []
		var seen = Set<String>()
		for id in sectionOrder {
			if let section = byID[id], seen.insert(id).inserted {
				result.append(section)
			}
		}
		for section in sections where seen.insert(section.id).inserted {
			result.append(section)
		}
		return result
	}

	/// Toggles a property between visible and hidden, switching into Custom mode without discarding prior edits.
	mutating func toggle(_ property: Property) {
		let targetVisible = !isVisible(property)
		enterCustomIfNeeded()
		setCustomVisible(targetVisible, for: property)
	}

	/// Shows or hides every property in `properties`, switching into Custom mode without discarding prior edits.
	mutating func setAll(_ properties: [Property], visible: Bool) {
		enterCustomIfNeeded()
		for property in properties {
			setCustomVisible(visible, for: property)
		}
	}

	private mutating func enterCustomIfNeeded() {
		guard mode != .custom else { return }
		if !hasCustomOverrides {
			customBaseIsAdvanced = (mode == .advanced)
		}
		mode = .custom
	}

	private mutating func setCustomVisible(_ visible: Bool, for property: Property) {
		let key = property.key
		let baseVisible = customBaseIsAdvanced || property.level == .simple
		if visible == baseVisible {
			hiddenSpecs.remove(key)
			shownSpecs.remove(key)
		} else if visible {
			hiddenSpecs.remove(key)
			shownSpecs.insert(key)
		} else {
			shownSpecs.remove(key)
			hiddenSpecs.insert(key)
		}
	}
}

/// Reads and writes `SpecVisibility` from `Defaults` inside a SwiftUI view.
@propertyWrapper
struct SpecVisibilitySetting: DynamicProperty {
	@Default(.specVisibilityMode) private var mode
	@Default(.customSpecsBaseAdvanced) private var customBaseIsAdvanced
	@Default(.shownSpecs) private var shownSpecs
	@Default(.hiddenSpecs) private var hiddenSpecs
	@Default(.sectionOrder) private var sectionOrder

	var wrappedValue: SpecVisibility {
		get {
			SpecVisibility(
				mode: mode,
				customBaseIsAdvanced: customBaseIsAdvanced,
				shownSpecs: shownSpecs,
				hiddenSpecs: hiddenSpecs,
				sectionOrder: sectionOrder
			)
		}
		nonmutating set {
			mode = newValue.mode
			customBaseIsAdvanced = newValue.customBaseIsAdvanced
			shownSpecs = newValue.shownSpecs
			hiddenSpecs = newValue.hiddenSpecs
			sectionOrder = newValue.sectionOrder
		}
	}

	var projectedValue: Binding<SpecVisibility> {
		Binding {
			wrappedValue
		} set: { newValue in
			wrappedValue = newValue
		}
	}
}
