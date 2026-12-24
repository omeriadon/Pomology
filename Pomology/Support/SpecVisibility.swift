import Defaults
import SwiftUI

/// Which set of specs appears across device pages and comparisons. The table has its own columns.
nonisolated enum SpecVisibilityMode: String, Defaults.Serializable, Sendable {
	case simple, advanced

	/// For a switch that turns the advanced specs on and off.
	var isAdvanced: Bool {
		get { self == .advanced }
		set { self = newValue ? .advanced : .simple }
	}
}

/// Whether each spec is shown. The pages decide how specs are laid out, so all anyone can choose is Simple or Advanced.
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

	func isVisible(_ property: Property) -> Bool {
		!Self.isAlwaysHidden(property) && (mode.isAdvanced || property.level == .simple)
	}
}

/// Reads and writes `SpecVisibility` from `Defaults` inside a SwiftUI view.
@propertyWrapper
struct SpecVisibilitySetting: DynamicProperty {
	@Default(.specVisibilityMode) private var mode

	var wrappedValue: SpecVisibility {
		get { SpecVisibility(mode: mode) }
		nonmutating set { mode = newValue.mode }
	}
}
