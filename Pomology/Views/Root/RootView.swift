import Defaults
import SwiftData
import SwiftUI

/// The same screens everywhere. Adapts to window size between a split view and a tab bar.
struct RootView: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.modelContext) private var modelContext
	@Environment(Browser.self) private var browser
	@Environment(\.scenePhase) private var scenePhase
	@Query private var saved: [SavedDevice]
	@Default(.devicesMode) private var mode
	#if os(macOS)
		@State private var columnVisibility: NavigationSplitViewVisibility = .all
	#else
		@State private var columnVisibility: NavigationSplitViewVisibility = .automatic
	#endif

	var body: some View {
		@Bindable var browser = browser
		GeometryReader { proxy in
			#if os(macOS)
				let isWide = true
			#else
				let isWide = proxy.size.width >= 670 && proxy.size.height >= 500
			#endif
			Group {
				if isWide {
					splitView(width: proxy.size.width)
				} else {
					tabView
				}
			}
		}
		.task {
			showTab(browser.tab)
			CurrentDevice.ensureOwned(in: catalogue, context: modelContext)
			ensureDetailSelection(for: browser.sidebarSelection ?? .category(browser.category))
			browser.remember(browser.location)
			await CloudSync.keepFresh(context: modelContext)
		}
		.onChange(of: browser.location) { _, newValue in
			browser.remember(newValue)
		}
		.onChange(of: scenePhase) { _, newValue in
			if newValue == .active {
				Task { await CloudSync.nudge(context: modelContext) }
			}
		}
		.onChange(of: browser.sidebarSelection) { _, newValue in
			let destination = newValue ?? .category(browser.category)
			ensureDetailSelection(for: destination)
			switch destination {
				case .category: browser.tab = .devices
				case .software: browser.tab = .software
				case .collection: browser.tab = .collection
				case .chips, .accessory, .more: browser.tab = .more
			}
		}
		.onChange(of: browser.tab) { _, newValue in
			showTab(newValue)
		}
	}

	/// Moves the sidebar to the column a tab shows, so a restored tab and the wide window agree.
	private func showTab(_ tab: AppTab) {
		switch tab {
			case .devices:
				if case .category = browser.sidebarSelection { return }
				browser.sidebarSelection = .category(browser.category)
			case .software:
				browser.sidebarSelection = .software
			case .collection:
				browser.sidebarSelection = .collection
			case .more:
				switch browser.sidebarSelection {
					case .chips, .accessory, .more: return
					default: browser.sidebarSelection = .more
				}
		}
	}

	/// Table and compare fill the window, so they drop the list column and sit beside the sidebar.
	@ViewBuilder private func splitView(width: CGFloat) -> some View {
		let destination = browser.sidebarSelection ?? .category(browser.category)
		if case .category = destination, mode != .list {
			splitChrome(width: width) {
				NavigationSplitView(columnVisibility: $columnVisibility) {
					sidebar
				} detail: {
					detailColumn(for: destination, showsListColumn: false)
						.toolbar { historyButtons }
						// Links swap this column rather than pushing another page onto it.
						.environment(\.replacesDetail, true)
				}
			}
		} else {
			splitChrome(width: width) {
				NavigationSplitView(columnVisibility: $columnVisibility) {
					sidebar
				} content: {
					contentColumn(for: destination)
						.navigationSplitViewColumnWidth(min: 334, ideal: 360, max: 460)
						.toolbar { historyButtons }
				} detail: {
					detailColumn(for: destination, showsListColumn: true)
						// Links swap this column rather than pushing another page onto it.
						.environment(\.replacesDetail, true)
				}
			}
		}
	}

	private func splitChrome(width: CGFloat, @ViewBuilder _ split: () -> some View) -> some View {
		split()
			.navigationSplitViewStyle(.balanced)
		#if os(macOS)
			// No title in the toolbar: it splits the buttons into groups with a divider between them.
			.toolbar(removing: .title)
		#endif
		#if os(iOS)
		.onAppear {
			updateSplitVisibility(width: width)
		}
		.onChange(of: width >= 1000) { _, _ in
			updateSplitVisibility(width: width)
		}
		#endif
	}

	@ViewBuilder private var sidebar: some View {
		@Bindable var browser = browser
		List(selection: $browser.sidebarSelection) {
			Section("Devices") {
				ForEach(DeviceCategory.allCases) { category in
					Label(category.title, systemImage: category.symbol)
						.tag(SidebarDestination.category(category))
				}
			}
			Section("Catalogue") {
				Label("Software", systemImage: "square.stack.3d.up")
					.tag(SidebarDestination.software)
				Label("Chips", systemImage: "cpu")
					.tag(SidebarDestination.chips)
			}
			Section("Accessories") {
				ForEach(visibleAccessoryKinds) { kind in
					Label { Text(kind.title) } icon: { kind.icon }
						.tag(SidebarDestination.accessory(kind))
				}
			}
			Section("Library") {
				Label("Collection", systemImage: "rectangle.stack")
					.tag(SidebarDestination.collection)
			}
			Section("More") {
				Label("More", systemImage: "ellipsis")
					.tag(SidebarDestination.more)
			}
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
		#if os(iOS)
			.toolbarTitleView("Pomology")
		#endif
			.navigationSplitViewColumnWidth(min: 180, ideal: 205, max: 250)
	}

	/// Back and forward, which sit next to the sidebar toggle.
	private var historyButtons: some ToolbarContent {
		ToolbarItemGroup(placement: .navigation) {
			Button("Back", systemImage: "chevron.backward") { browser.goBack() }
				.disabled(!browser.canGoBack)
			Button("Forward", systemImage: "chevron.forward") { browser.goForward() }
				.disabled(!browser.canGoForward)
		}
	}

	@ViewBuilder private func contentColumn(for destination: SidebarDestination) -> some View {
		@Bindable var browser = browser
		switch destination {
			case let .category(category):
				DeviceCategoryContentColumn(category: category, selection: $browser.detailSelection)
					.id(category)
			case .software:
				SoftwareView(selection: $browser.detailSelection)
			case .chips:
				ChipsView(selection: $browser.detailSelection)
			case let .accessory(kind):
				AccessoryCategoryView(kind: kind, selection: $browser.detailSelection)
					.id(kind)
			case .collection:
				CollectionView(selection: $browser.detailSelection)
			case .more:
				MoreView(selection: $browser.detailSelection)
		}
	}

	@ViewBuilder private func detailColumn(for destination: SidebarDestination, showsListColumn: Bool) -> some View {
		@Bindable var browser = browser
		switch destination {
			case let .category(category):
				DeviceCategoryDetailColumn(category: category, selection: $browser.detailSelection, hasListColumn: showsListColumn)
					.id(category)
			default:
				if let selected = validDetailSelection(for: destination) {
					NavigationStack {
						DestinationView(route: selected)
							.navigationDestination(for: Route.self, destination: { DestinationView(route: $0) })
					}
					.id(selected)
				} else {
					emptyDetail(for: destination)
				}
		}
	}

	@ViewBuilder private func emptyDetail(for destination: SidebarDestination) -> some View {
		switch destination {
			case let .accessory(kind):
				ContentUnavailableView {
					Label { Text("No \(kind.title) Yet") } icon: { kind.icon }
				}
			case .collection:
				ContentUnavailableView("No Saved Devices", systemImage: "rectangle.stack")
			default:
				ContentUnavailableView("Select an Item", systemImage: "sidebar.left")
		}
	}

	private var tabView: some View {
		@Bindable var browser = browser
		return TabView(selection: $browser.tab) {
			Tab("Devices", systemImage: CurrentDevice.symbol(in: catalogue), value: .devices) {
				screen(.devices) { DevicesView() }
			}
			Tab("Software", systemImage: "square.stack.3d.up", value: .software) {
				screen(.software) { SoftwareView() }
			}
			Tab("Collection", systemImage: "books.vertical", value: .collection) {
				screen(.collection) { CollectionView() }
			}
			Tab("More", systemImage: "ellipsis", value: .more) {
				screen(.more) { MoreView() }
			}
		}
	}

	private var visibleAccessoryKinds: [Part.Kind] {
		Part.Kind.accessoryKinds.filter {
			Part.Kind.defaultAccessoryKinds.contains($0) || !catalogue.parts($0).isEmpty
		}
	}

	#if os(iOS)
		private func updateSplitVisibility(width: CGFloat) {
			let target: NavigationSplitViewVisibility = width >= 1000 ? .all : .doubleColumn
			if columnVisibility != target {
				columnVisibility = target
			}
		}
	#endif

	private func ensureDetailSelection(for destination: SidebarDestination) {
		if validDetailSelection(for: destination) == nil {
			browser.detailSelection = defaultDetailSelection(for: destination)
		}
	}

	private func validDetailSelection(for destination: SidebarDestination) -> Route? {
		guard let current = browser.detailSelection else { return nil }
		switch (destination, current) {
			case let (.category(category), .device(id)):
				return catalogue.device(id)?.category == category.rawValue ? current : nil
			case let (.software, .system(id)):
				return catalogue.system(id) != nil ? current : nil
			case let (.chips, .part(id)):
				return catalogue.parts[id].map { Part.Kind.chipKinds.contains($0.type) } == true ? current : nil
			case let (.accessory(kind), .part(id)):
				return catalogue.parts[id]?.type == kind ? current : nil
			case let (.collection, .device(id)):
				guard let group = catalogue.group(id) else { return nil }
				let currentDeviceID = catalogue.currentDevice?.id
				let isSaved = saved.isAnyOwned(in: group, currentDeviceID: currentDeviceID) || saved.isBookmarked(group)
				return isSaved ? current : nil
			case (.more, .settings), (.more, .about):
				return current
			default:
				return nil
		}
	}

	private func defaultDetailSelection(for destination: SidebarDestination) -> Route? {
		switch destination {
			case let .category(category):
				return browser.results(in: catalogue, saved: saved, category: category).first.map { .device($0.primary.id) }
			case .software:
				return catalogue.systems.first.map { .system($0.id) }
			case .chips:
				return Part.Kind.chipKinds.lazy.flatMap { catalogue.parts($0) }.first.map { .part($0.id) }
			case let .accessory(kind):
				return catalogue.parts(kind).first.map { .part($0.id) }
			case .collection:
				let currentDeviceID = catalogue.currentDevice?.id
				let owned = catalogue.devices.first { saved.isOwned($0, currentDeviceID: currentDeviceID) }
				let bookmarked = catalogue.groups.first { saved.isBookmarked($0) }?.primary
				return (owned ?? bookmarked).map { .device($0.id) }
			case .more:
				return .settings
		}
	}

	private func screen(_ tab: AppTab, @ViewBuilder content: () -> some View) -> some View {
		NavigationStack(path: browser.path(for: tab)) {
			content()
				.navigationDestination(for: Route.self, destination: { DestinationView(route: $0) })
		}
	}
}

struct DestinationView: View {
	@Environment(\.catalogue) private var catalogue
	let route: Route

	var body: some View {
		switch route {
			case let .device(id):
				if let device = catalogue.device(id) { DeviceView(device: device) } else { missing }
			case let .part(id):
				if let part = catalogue.parts[id] { PartView(part: part) } else { missing }
			case let .system(id):
				if let system = catalogue.system(id) { SystemView(system: system) } else { missing }
			case .settings:
				SettingsView()
			case .about:
				AboutView()
			case let .kind(kind):
				AccessoryCategoryView(kind: kind)
		}
	}

	private var missing: some View {
		ContentUnavailableView("Not in the Catalogue", systemImage: "questionmark")
	}
}
