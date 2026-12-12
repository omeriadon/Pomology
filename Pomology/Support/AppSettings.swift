import SwiftUI

/// Keys and default values for everything in Settings.
enum Setting {
	static let showsTable = "showsTable"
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
			#if os(macOS)
			.containerBackground(isTranslucent ? AnyShapeStyle(.regularMaterial) : AnyShapeStyle(.windowBackground), for: .window)
			#endif
	}
}
