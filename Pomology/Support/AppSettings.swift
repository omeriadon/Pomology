import Defaults
import SwiftUI
#if os(macOS)
	import AppKit
#endif

nonisolated extension DeviceCategory: Defaults.Serializable {}
nonisolated extension Region: Defaults.Serializable {}

/// Everything Pomology remembers. Settings sync through iCloud; what's being looked at stays on each device.
nonisolated extension Defaults.Keys {
	static let devicesMode = Key<DevicesMode>("devicesMode", default: .list)
	/// The specs picked for the table, by `DeviceCategory` and `Property.key`. A kind of device that's missing shows the main ones.
	static let tableColumns = Key<[String: [String]]>("tableColumns", default: [:])
	static let tableHighlights = Key<Bool>("tableHighlights", default: true)
	/// How each table column is coloured, by `TableColumnStyle.key`. One that's missing is worked out from its values.
	static let tableStyles = Key<[String: TableColumnStyle]>("tableStyles", default: [:])
	static let deviceCategory = Key<DeviceCategory>("deviceCategory", default: .iphone)

	static let specVisibilityMode = Key<SpecVisibilityMode>("specVisibilityMode", default: .simple, iCloud: true)
	/// Stored under `Region.key`, which `Region.current` reads without this package, as widgets don't link it.
	static let region = Key<Region>(Region.key, default: Region.device, iCloud: true)
	static let units = Key<UnitSystem>("units", default: .metric, iCloud: true)
	static let listImageSize = Key<ListImageSize>("listImageSize", default: .standard, iCloud: true)
	static let differencesOnly = Key<Bool>("differencesOnly", default: true, iCloud: true)
	static let haptics = Key<Bool>("haptics", default: true, iCloud: true)
	/// Whether band grids show the larger of their two column counts. The stored name is from when that was three.
	static let bandsDense = Key<Bool>("bandsThreeAcross", default: true, iCloud: true)

	/// The tabs pinned to the bar, by `AppTab.identifier`, in order. Syncs like the other settings.
	static let pinnedTabs = Key<[String]>("pinnedTabs", default: ["devices", "software", "collection"], iCloud: true)

	/// Where you are in the app. Deliberately not iCloud, so it stays on this device.
	static let navigation = Key<SavedNavigation>("navigation", default: SavedNavigation())

	// Combines variants of the same device into one list row. Deliberately not iCloud, so each platform keeps its own preference.
	#if os(macOS)
		static let combineVariants = Key<Bool>("combineVariants", default: false)
	#else
		static let combineVariants = Key<Bool>("combineVariants", default: true)
	#endif
}

/// Restored at launch so the app comes back exactly where it was quit.
nonisolated struct SavedNavigation: Codable, Equatable, Defaults.Serializable {
	var tab: AppTab = .devices
	var paths: [AppTab: [Route]] = [:]
	/// The last few tabs and lists opened, oldest first. Recent in All shows the newest of them that aren't pinned.
	var picks: [RecentItem] = []
	var sidebar: SidebarDestination?
	var detail: Route?
	/// The page last open under each sidebar item.
	var details: [SidebarDestination: Route] = [:]
	var collection: CollectionSection = .owned
	var showsAll = false
	var customisesAll = false
	var sheet: OpenSheet?
	var searches: [DeviceCategory: String] = [:]
	var compareSearches: [DeviceCategory: String] = [:]
	var families: Set<String> = []
	var chipKinds: Set<Part.Kind> = []
	var platforms: Set<OperatingSystem.Platform> = []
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
		// A save can name a sidebar item that's gone, such as More. Its page says where that is now.
		if sidebar == nil, let detail { sidebar = SidebarDestination(formerlyUnderMore: detail) }
		if var list = try? values.nestedUnkeyedContainer(forKey: .details) { details = Self.readPages(from: &list) }
		collection = read(.collection, or: collection)
		showsAll = read(.showsAll, or: showsAll)
		customisesAll = read(.customisesAll, or: customisesAll)
		sheet = read(.sheet, or: sheet)
		searches = read(.searches, or: searches)
		compareSearches = read(.compareSearches, or: compareSearches)
		families = read(.families, or: families)
		chipKinds = read(.chipKinds, or: chipKinds)
		platforms = read(.platforms, or: platforms)
		sortRow = read(.sortRow, or: sortRow)
		sortAscending = read(.sortAscending, or: sortAscending)
		compared = read(.compared, or: compared)
	}

	/// The remembered pages, one pair at a time, so a sidebar item that's gone only drops its own. A dictionary with
	/// keys like these is saved as a list of keys and values in turn.
	private static func readPages(from list: inout any UnkeyedDecodingContainer) -> [SidebarDestination: Route] {
		var details: [SidebarDestination: Route] = [:]
		while !list.isAtEnd {
			// `superDecoder` moves past the item even when it can't be read.
			guard let key = try? list.superDecoder(), let value = try? list.superDecoder() else { break }
			if let destination = try? SidebarDestination(from: key), let route = try? Route(from: value) {
				details[destination] = route
			}
		}
		return details
	}
}

nonisolated enum DevicesMode: String, CaseIterable, Identifiable, Defaults.Serializable {
	case list, table, compare

	var id: Self { self }
	var title: String {
		switch self {
			case .list: String(localized: "List")
			case .table: String(localized: "Table")
			case .compare: String(localized: "Compare")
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

#if os(macOS)
	/// Mac's large artwork is a little smaller, as its rows are wider.
	private nonisolated let largeListArtSide: CGFloat = 72
#else
	private nonisolated let largeListArtSide: CGFloat = 84
#endif

/// How big the square artwork is in every catalogue list row.
nonisolated enum ListImageSize: String, CaseIterable, Identifiable, Defaults.Serializable {
	case standard, large

	var id: Self { self }

	var title: String {
		switch self {
			case .standard: String(localized: "Standard")
			case .large: String(localized: "Large")
		}
	}

	/// The square side length of a list row's artwork. Mac has a smaller large size, as its rows are wider.
	var length: CGFloat {
		switch self {
			case .standard: 66
			case .large: largeListArtSide
		}
	}

	/// The corner radius of a list row's artwork, in proportion to its side.
	var cornerRadius: CGFloat { length * 0.2 }

	/// The clear space around a list row's artwork. Only iOS has it, so the artwork sits inside a small buffer.
	var artInset: CGFloat {
		#if os(iOS)
			length * 0.08
		#else
			0
		#endif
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

extension AnyTransition {
	static var blurOpacity: AnyTransition { AnyTransition(BlurOpacityTransition()) }
}

extension EnvironmentValues {
	@Entry var catalogue = Catalogue.bundled
	/// Which stack a page is in, so the same page in two tabs is remembered separately.
	@Entry var screenScope = "window"
	/// List artwork size, read once per window so every row doesn't subscribe to `UserDefaults`.
	@Entry var listImageSize = ListImageSize.standard
	/// The current window's usable width, used to cap floating cards and popovers.
	@Entry var windowWidth: CGFloat?
}

extension View {
	/// Haptics that respect the Settings switch.
	func haptic(_ feedback: SensoryFeedback, trigger: some Equatable) -> some View {
		modifier(HapticModifier(feedback: feedback, trigger: trigger))
	}

	/// The same, but quiet when the change is only because the page now shows something else.
	func haptic(_ feedback: SensoryFeedback, trigger: some Equatable, on page: String) -> some View {
		modifier(PageHapticModifier(feedback: feedback, trigger: PageTrigger(page: page, value: trigger)))
	}

	/// Scrolls back to the top when a page that stays on screen moves on to something else.
	func returnsToTop(for page: String) -> some View {
		modifier(ReturnsToTopModifier(page: page))
	}

	/// The app's accent, font and scrolling, and makes the whole window translucent and rounder on Mac.
	func windowStyle(roundsTopCorners: Bool = true) -> some View {
		modifier(WindowStyleModifier(roundsTopCorners: roundsTopCorners))
	}

	/// Applies the toggle accent colour from the asset catalogue.
	func toggleAccent() -> some View {
		tint(.toggleAccent)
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

private struct PageTrigger<Value: Equatable>: Equatable {
	let page: String
	let value: Value
}

private struct PageHapticModifier<Value: Equatable>: ViewModifier {
	@Default(.haptics) private var haptics
	let feedback: SensoryFeedback
	let trigger: PageTrigger<Value>

	func body(content: Content) -> some View {
		content.sensoryFeedback(feedback, trigger: trigger) { old, new in haptics && old.page == new.page }
	}
}

private struct ReturnsToTopModifier: ViewModifier {
	@State private var position = ScrollPosition(edge: .top)
	let page: String

	func body(content: Content) -> some View {
		content
			.scrollPosition($position)
			.onChange(of: page) { position.scrollTo(edge: .top) }
	}
}

extension Color {
	/// The accent from the asset catalogue. `Color.accentColor` would follow the Mac's own accent setting instead.
	static let appAccent = Color("AccentColor")
	/// Contrasting ink for text and icons drawn over `appAccent`.
	static let onAccent = Color("OnAccent")
	/// Accent colour for toggle switches.
	static let toggleAccent = Color("ToggleAccent")
}

private struct WindowStyleModifier: ViewModifier {
	@Default(.listImageSize) private var listImageSize
	@State private var windowWidth: CGFloat?
	let roundsTopCorners: Bool

	func body(content: Content) -> some View {
		content
			// Read from the store, so every window redraws when an update arrives.
			.environment(\.catalogue, CatalogueStore.shared.catalogue)
			.environment(\.listImageSize, listImageSize)
			.environment(\.windowWidth, windowWidth)
			.onGeometryChange(for: CGFloat.self, of: \.size.width) { windowWidth = $0 }
			.tint(.appAccent)
			.fontDesign(.monospaced)
			.scrollEdgeEffectStyle(.soft, for: .all)
		#if os(macOS)
			.containerBackground(.regularMaterial, for: .window)
			.background { WindowCorners(radius: 26, roundsTop: roundsTopCorners) }
		#endif
	}
}

#if os(macOS)
	/// Rounds the window it's in. AppKit has no public way to, so this asks `NSWindow` privately
	/// and leaves the window as it is if a future macOS drops the methods.
	private struct WindowCorners: NSViewRepresentable {
		let radius: CGFloat
		/// Otherwise the top corners keep the system's radius.
		let roundsTop: Bool

		func makeNSView(context _: Context) -> CornerView {
			CornerView(radius: radius, roundsTop: roundsTop)
		}

		func updateNSView(_: CornerView, context _: Context) {}

		final class CornerView: NSView {
			private let radius: CGFloat
			private let roundsTop: Bool

			init(radius: CGFloat, roundsTop: Bool) {
				self.radius = radius
				self.roundsTop = roundsTop
				super.init(frame: .zero)
			}

			@available(*, unavailable)
			required init?(coder _: NSCoder) {
				fatalError("Not made from a nib")
			}

			override func viewDidMoveToWindow() {
				super.viewDidMoveToWindow()
				let getter = NSSelectorFromString("_cornerRadii")
				let setter = NSSelectorFromString("_setCornerRadii:")
				guard let window, window.responds(to: getter), window.responds(to: setter),
				      let radii = (window.value(forKey: "_cornerRadii") as? NSObject)?.copy() as? NSObject,
				      radii.responds(to: NSSelectorFromString("setBottomLeft:"))
				else { return }
				let keys = roundsTop ? ["topLeft", "topRight", "bottomLeft", "bottomRight"] : ["bottomLeft", "bottomRight"]
				for key in keys {
					radii.setValue(radius, forKey: key)
				}
				window.perform(setter, with: radii)
			}
		}
	}
#endif
