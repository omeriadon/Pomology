import SwiftUI

/// Keys and default values for everything in Settings.
enum Setting {
	static let devicesMode = "devicesMode"
	static let showsAdvanced = "showsAdvanced"
	static let theme = "theme"
	static let units = "units"
	static let isTranslucent = "isTranslucent"
	static let differencesOnly = "differencesOnly"
	static let highlightsBetter = "highlightsBetter"
	static let showsRail = "showsRail"
	static let showsWikipedia = "showsWikipedia"
	static let haptics = "haptics"
}

enum DevicesMode: String, CaseIterable, Identifiable {
	case list, table, compare

	var id: Self { self }
	var title: String {
		switch self {
		case .list: "List"
		case .table: "Table"
		case .compare: "Compare"
		}
	}

	var symbol: String {
		switch self {
		case .list: "list.bullet"
		case .table: "tablecells"
		case .compare: "square.split.2x1"
		}
	}
}

/// Blurs and fades views in and out instead of using the system blur-replace transition.
struct BlurOpacityTransition: Transition {
	var radius: CGFloat = 10

	func body(content: Content, phase: TransitionPhase) -> some View {
		content
			.blur(radius: phase.isIdentity ? 0 : radius)
			.opacity(phase.isIdentity ? 1 : 0)
	}
}

extension Transition where Self == BlurOpacityTransition {
	static var blurOpacity: BlurOpacityTransition { BlurOpacityTransition() }
}

enum Theme: String, CaseIterable, Identifiable {
	case system, light, dark

	var id: Self { self }
	var title: String { rawValue.capitalized }
	var colorScheme: ColorScheme? {
		switch self {
		case .system: nil
		case .light: .light
		case .dark: .dark
		}
	}
}

extension EnvironmentValues {
	@Entry var catalogue = Catalogue.bundled
}

extension View {
	/// Haptics that respect the Settings switch.
	func haptic<Trigger: Equatable>(_ feedback: SensoryFeedback, trigger: Trigger) -> some View {
		modifier(HapticModifier(feedback: feedback, trigger: trigger))
	}

	/// Applies the chosen theme, and makes the whole window translucent on Mac.
	func windowStyle() -> some View {
		modifier(WindowStyleModifier())
	}
}

private struct HapticModifier<Trigger: Equatable>: ViewModifier {
	@AppStorage(Setting.haptics) private var haptics = true
	let feedback: SensoryFeedback
	let trigger: Trigger

	func body(content: Content) -> some View {
		content.sensoryFeedback(feedback, trigger: trigger) { _, _ in haptics }
	}
}

private struct WindowStyleModifier: ViewModifier {
	@AppStorage(Setting.theme) private var theme = Theme.system
	@AppStorage(Setting.isTranslucent) private var isTranslucent = true

	func body(content: Content) -> some View {
		content
			.preferredColorScheme(theme.colorScheme)
			.scrollEdgeEffectStyle(.soft, for: .all)
			#if os(macOS)
			.containerBackground(isTranslucent ? AnyShapeStyle(.regularMaterial) : AnyShapeStyle(.windowBackground), for: .window)
			#endif
	}
}
