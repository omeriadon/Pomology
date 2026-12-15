import Defaults
import SwiftUI
#if os(iOS)
	import UIKit
#endif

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
	/// How far down each page is scrolled.
	static let scrollPositions = Key<[String: Double]>("scrollPositions", default: [:])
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
	var sizes: [String: String] = [:]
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
		sizes = read(.sizes, or: sizes)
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
	/// Remembers how far down this screen is scrolled, and puts it back after a relaunch.
	/// `page` is unique within a stack, and starts with `root.` for screens that aren't pushed.
	func keepsScrollPosition(_ page: String) -> some View {
		modifier(ScrollPositionModifier(page: page))
	}
}

private struct ScrollPositionModifier: ViewModifier {
	@Environment(Browser.self) private var browser: Browser?
	@Environment(\.screenScope) private var scope
	let page: String

	func body(content: Content) -> some View {
		#if os(iOS)
			let key = "\(scope)/\(page)"
			content.background {
				if let browser {
					ScrollKeeper(restore: { browser.takeScroll(key) }, save: { browser.keepScroll($0, for: key) })
						.id(key)
				}
			}
		#else
			content
		#endif
	}
}

#if os(iOS)
	/// Sits behind a list or scroll view and reads its position. SwiftUI can't put a `List` back to a position itself.
	private struct ScrollKeeper: UIViewRepresentable {
		let restore: () -> Double?
		let save: (Double) -> Void

		func makeUIView(context _: Context) -> ScrollProbe {
			let probe = ScrollProbe()
			probe.isUserInteractionEnabled = false
			probe.restore = restore
			probe.save = save
			return probe
		}

		func updateUIView(_ probe: ScrollProbe, context _: Context) {
			probe.save = save
		}
	}

	private final class ScrollProbe: UIView {
		var restore: (() -> Double?)?
		var save: ((Double) -> Void)?
		private var observation: NSKeyValueObservation?
		private var search: Task<Void, Never>?

		override func didMoveToWindow() {
			super.didMoveToWindow()
			guard window != nil, observation == nil, search == nil else { return }
			search = Task { [weak self] in
				await self?.attach()
				self?.search = nil
			}
		}

		private func attach() async {
			// The list may not be there yet just after the screen appears.
			var found: UIScrollView?
			for _ in 0 ..< 10 where found == nil {
				try? await Task.sleep(for: .milliseconds(30))
				found = scrollView()
			}
			guard let found else { return }
			if let position = restore?() {
				// Lazy content may not be tall enough on the first go.
				for _ in 0 ..< 10 {
					found.layoutIfNeeded()
					let top = found.adjustedContentInset.top
					let furthest = found.contentSize.height + found.adjustedContentInset.bottom - found.bounds.height
					let wanted = position - top
					found.contentOffset.y = max(-top, min(wanted, furthest))
					if wanted <= furthest { break }
					try? await Task.sleep(for: .milliseconds(30))
				}
			}
			observation = found.observe(\.contentOffset) { [weak self] scrollView, _ in
				MainActor.assumeIsolated {
					guard let self, self.window != nil else { return }
					self.save?(scrollView.contentOffset.y + scrollView.adjustedContentInset.top)
				}
			}
		}

		/// The nearest scroll view that this sits behind.
		private func scrollView() -> UIScrollView? {
			guard window != nil else { return nil }
			let centre = convert(CGPoint(x: bounds.midX, y: bounds.midY), to: nil)
			var ancestor = superview
			while let view = ancestor {
				if let found = Self.scrollView(in: view, containing: centre) { return found }
				ancestor = view.superview
			}
			return nil
		}

		private static func scrollView(in view: UIView, containing point: CGPoint) -> UIScrollView? {
			guard !view.isHidden else { return nil }
			if let scrollView = view as? UIScrollView, scrollView.bounds.height > 100, scrollView.convert(scrollView.bounds, to: nil).contains(point) {
				return scrollView
			}
			for child in view.subviews {
				if let found = scrollView(in: child, containing: point) { return found }
			}
			return nil
		}
	}
#endif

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
