import Defaults
import SwiftUI

nonisolated extension DeviceCategory: Defaults.Serializable {}

/// Everything Pomology remembers. Settings sync through iCloud; what's being looked at stays on each device.
nonisolated extension Defaults.Keys {
	static let devicesMode = Key<DevicesMode>("devicesMode", default: .list)
	static let deviceCategory = Key<DeviceCategory>("deviceCategory", default: .iphone)

	static let showsAdvanced = Key<Bool>("showsAdvanced", default: false, iCloud: true)
	static let units = Key<UnitSystem>("units", default: .metric, iCloud: true)
	static let differencesOnly = Key<Bool>("differencesOnly", default: true, iCloud: true)
	static let highlightsBetter = Key<Bool>("highlightsBetter", default: true, iCloud: true)
	static let showsRail = Key<Bool>("showsRail", default: true, iCloud: true)
	static let showsWikipedia = Key<Bool>("showsWikipedia", default: true, iCloud: true)
	static let haptics = Key<Bool>("haptics", default: true, iCloud: true)
	static let bandsThreeAcross = Key<Bool>("bandsThreeAcross", default: true, iCloud: true)

	/// The tabs pinned to the bar, by `AppTab.identifier`, in order. Syncs like the other settings.
	static let pinnedTabs = Key<[String]>("pinnedTabs", default: ["devices", "software", "collection"], iCloud: true)

	/// Which tab is open and what each tab has pushed. Deliberately not iCloud, so it stays on this device.
	static let navigation = Key<SavedNavigation>("navigation", default: SavedNavigation())
}

/// Restored at launch so the app comes back on the same tab, with each tab's screens still open.
nonisolated struct SavedNavigation: Codable, Defaults.Serializable {
	var tab: AppTab = .devices
	var paths: [AppTab: [Route]] = [:]
	/// The last two tabs picked from All, oldest first. The recent tab is the newest of them that isn't pinned.
	var picks: [AppTab] = []
}

nonisolated enum DevicesMode: String, CaseIterable, Identifiable, Defaults.Serializable {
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

extension EnvironmentValues {
	@Entry var catalogue = Catalogue.bundled
}

extension View {
	/// Haptics that respect the Settings switch.
	func haptic(_ feedback: SensoryFeedback, trigger: some Equatable) -> some View {
		modifier(HapticModifier(feedback: feedback, trigger: trigger))
	}

	/// The app's font and scrolling, and makes the whole window translucent on Mac.
	func windowStyle() -> some View {
		modifier(WindowStyleModifier())
	}
}

private struct HapticModifier<Trigger: Equatable>: ViewModifier {
	@Default(.haptics) private var haptics
	let feedback: SensoryFeedback
	let trigger: Trigger

	func body(content: Content) -> some View {
		content.sensoryFeedback(feedback, trigger: trigger) { _, _ in haptics }
	}
}

private struct WindowStyleModifier: ViewModifier {
	func body(content: Content) -> some View {
		content
			.fontDesign(.monospaced)
			.scrollEdgeEffectStyle(.soft, for: .all)
		#if os(macOS)
			.containerBackground(.regularMaterial, for: .window)
		#endif
	}
}
