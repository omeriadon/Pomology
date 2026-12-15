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

	/// Where you are in the app. Deliberately not iCloud, so it stays on this device.
	static let navigation = Key<SavedNavigation>("navigation", default: SavedNavigation())
}

/// Restored at launch so the app comes back exactly where it was quit.
nonisolated struct SavedNavigation: Codable, Defaults.Serializable {
	var tab: AppTab = .devices
	var paths: [AppTab: [Route]] = [:]
	/// The last two tabs picked from All, oldest first. The recent tab is the newest of them that isn't pinned.
	var picks: [AppTab] = []
	var sidebar: SidebarDestination?
	var detail: Route?
	var collection: CollectionSection = .owned
	var showsAll = false
	var customisesAll = false
	var sheet: OpenSheet?
	var search = ""
	var compareSearch = ""
	var families: Set<String> = []
	var sortRow = "released"
	var sortAscending = false
	var compared: [DeviceCategory: [String]] = [:]

	init() {}

	/// Anything missing, as in a save from an older version, takes its default.
	init(from decoder: any Decoder) throws {
		let values = try decoder.container(keyedBy: CodingKeys.self)
		func read<Value: Decodable>(_ key: CodingKeys, or fallback: Value) -> Value {
			(try? values.decode(Value.self, forKey: key)) ?? fallback
		}
		tab = read(.tab, or: tab)
		paths = read(.paths, or: paths)
		picks = read(.picks, or: picks)
		sidebar = read(.sidebar, or: sidebar)
		detail = read(.detail, or: detail)
		collection = read(.collection, or: collection)
		showsAll = read(.showsAll, or: showsAll)
		customisesAll = read(.customisesAll, or: customisesAll)
		sheet = read(.sheet, or: sheet)
		search = read(.search, or: search)
		compareSearch = read(.compareSearch, or: compareSearch)
		families = read(.families, or: families)
		sortRow = read(.sortRow, or: sortRow)
		sortAscending = read(.sortAscending, or: sortAscending)
		compared = read(.compared, or: compared)
	}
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
	/// Which stack a page is in, so the same page in two tabs is remembered separately.
	@Entry var screenScope = "window"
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
