import Defaults
import SwiftUI

/// Resolves whether each spec property is visible by combining the global
/// "Show Advanced Specs" preset with per-property overrides.
nonisolated struct SpecVisibility: Equatable, Sendable {
	var showsAdvanced: Bool
	var shownSpecs: Set<String>
	var hiddenSpecs: Set<String>

	static var current: SpecVisibility {
		SpecVisibility(
			showsAdvanced: Defaults[.showsAdvanced],
			shownSpecs: Defaults[.shownSpecs],
			hiddenSpecs: Defaults[.hiddenSpecs]
		)
	}

	/// Whether `property` is shown by default under the current preset and overrides.
	func isVisible(_ property: Property) -> Bool {
		if hiddenSpecs.contains(property.key) { return false }
		if shownSpecs.contains(property.key) { return true }
		return showsAdvanced || property.level == .simple
	}

	/// Whether `property` currently differs from what the `showsAdvanced` preset alone would show.
	func isCustomised(_ property: Property) -> Bool {
		let presetVisible = showsAdvanced || property.level == .simple
		return isVisible(property) != presetVisible
	}

	/// Whether any per-property overrides are saved.
	var hasOverrides: Bool {
		!hiddenSpecs.isEmpty || !shownSpecs.isEmpty
	}

	/// Toggles a property between visible and hidden.
	mutating func toggle(_ property: Property) {
		setVisible(!isVisible(property), for: property)
	}

	/// Sets visibility for `property`, storing an override only when it differs from the current preset.
	mutating func setVisible(_ visible: Bool, for property: Property) {
		let key = property.key
		let defaultVisible = showsAdvanced || property.level == .simple
		if visible == defaultVisible {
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

	/// Shows or hides all properties in `properties`.
	mutating func setAll(_ properties: [Property], visible: Bool) {
		for property in properties {
			setVisible(visible, for: property)
		}
	}

	/// Clears every per-property override while keeping `showsAdvanced`.
	mutating func resetOverrides() {
		shownSpecs.removeAll()
		hiddenSpecs.removeAll()
	}
}

/// Reads and writes `SpecVisibility` from `Defaults` inside a SwiftUI view.
@propertyWrapper
struct SpecVisibilitySetting: DynamicProperty {
	@Default(.showsAdvanced) private var showsAdvanced
	@Default(.shownSpecs) private var shownSpecs
	@Default(.hiddenSpecs) private var hiddenSpecs

	var wrappedValue: SpecVisibility {
		get {
			SpecVisibility(showsAdvanced: showsAdvanced, shownSpecs: shownSpecs, hiddenSpecs: hiddenSpecs)
		}
		nonmutating set {
			showsAdvanced = newValue.showsAdvanced
			shownSpecs = newValue.shownSpecs
			hiddenSpecs = newValue.hiddenSpecs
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
