import Defaults
import SwiftData
import SwiftUI

/// The Devices tab in narrow windows. Wide windows pick the device type in the sidebar.
struct DevicesView: View {
	/// Reads no state, so switching device type or mode never replaces what the menus belong to.
	var body: some View {
		DevicesContent()
			.toolbarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .navigation) {
					DeviceCategoryMenu()
				}
				ToolbarSpacer(.fixed, placement: .navigation)
				ToolbarItem(placement: .navigation) {
					DeviceModeMenu()
				}
				ToolbarItem(placement: .primaryAction) {
					DevicesFilterOrAdd()
				}
				ToolbarItem(placement: .primaryAction) {
					DevicesSortOrOptions()
				}
			}
	}
}

private struct DevicesContent: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Query private var saved: [SavedDevice]
	@Default(.devicesMode) private var mode

	var body: some View {
		@Bindable var browser = browser
		let category = browser.category
		let groups = browser.results(in: catalogue, saved: saved, category: category)
		ZStack {
			ZStack {
				switch mode {
					case .list:
						deviceContent(groups) { DeviceList(groups: groups) }
							.transition(.blurOpacity)
					case .table:
						deviceContent(groups) { DeviceTable(groups: groups, category: category) }
							.transition(.blurOpacity)
					case .compare:
						CompareView(category: category)
							.transition(.blurOpacity)
				}
			}
			.id(category)
			.transition(.blurOpacity)
		}
		.animation(reduceMotion ? nil : .smooth(duration: 0.28), value: mode)
		.animation(reduceMotion ? nil : .smooth(duration: 0.28), value: category)
		.searchable(
			text: mode == .compare ? $browser.compareSearch : $browser.search,
			prompt: Text(mode == .compare ? "Search specs" : "Name, chip or colour")
		)
		.haptic(.selection, trigger: category)
		.haptic(.selection, trigger: mode)
	}

	@ViewBuilder private func deviceContent(_ groups: [DeviceGroup], @ViewBuilder content: () -> some View) -> some View {
		if groups.isEmpty {
			DevicesEmptyView(isFiltering: browser.isFiltering, clearFilters: browser.clearFilters)
		} else {
			content()
		}
	}
}

private struct DevicesFilterOrAdd: View {
	@Environment(Browser.self) private var browser
	@Default(.devicesMode) private var mode

	var body: some View {
		if mode == .compare {
			CompareAddMenu(category: browser.category)
				.disabled(!browser.canCompareMore(for: browser.category))
		} else {
			FilterMenu(category: browser.category)
		}
	}
}

private struct DevicesSortOrOptions: View {
	@Environment(Browser.self) private var browser
	@Default(.devicesMode) private var mode

	var body: some View {
		if mode == .compare {
			CompareOptionsMenu(category: browser.category)
		} else {
			SortMenu()
		}
	}
}

struct DeviceCategoryContentColumn: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Query private var saved: [SavedDevice]
	@Default(.devicesMode) private var mode
	let category: DeviceCategory
	@Binding var selection: Route?

	var body: some View {
		@Bindable var browser = browser
		let groups = browser.results(in: catalogue, saved: saved, category: category)
		Group {
			if groups.isEmpty {
				DevicesEmptyView(isFiltering: browser.isFiltering, clearFilters: browser.clearFilters)
			} else {
				DeviceList(groups: groups, selection: $selection)
			}
		}
		#if os(iOS)
		// Left out on Mac: the title becomes its own toolbar group, with a divider after it.
		.toolbarTitleView(category.title)

		#endif
		.toolbarTitleDisplayMode(.inline)
		.modifier(DeviceListChrome(category: category, mode: mode, enabled: true))
	}
}

/// The search field, filter and sort. Sits on the list column, or on the detail column when table and
/// compare fill the window without one.
private struct DeviceListChrome: ViewModifier {
	@Environment(Browser.self) private var browser
	let category: DeviceCategory
	let mode: DevicesMode
	let enabled: Bool

	func body(content: Content) -> some View {
		if enabled {
			@Bindable var browser = browser
			content
				// One search field for the whole window. A second one anywhere in the split view makes AppKit
				// throw "already contains an item with the identifier com.apple.SwiftUI.search".
				.searchable(
					text: mode == .compare ? $browser.compareSearch : $browser.search,
					prompt: Text(mode == .compare ? "Search specs" : "Name, chip or colour")
				)
				.toolbar {
					ToolbarItemGroup(placement: .primaryAction) {
						FilterMenu(category: category)
						SortMenu()
					}
				}
		} else {
			content
		}
	}
}

struct DeviceCategoryDetailColumn: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Query private var saved: [SavedDevice]
	@Default(.devicesMode) private var mode
	@State private var path = NavigationPath()
	let category: DeviceCategory
	@Binding var selection: Route?
	/// False when table or compare fill the window, so this column also carries the search and filter.
	var hasListColumn = true

	var body: some View {
		@Bindable var browser = browser
		let groups = browser.results(in: catalogue, saved: saved, category: category)
		let selected = resolvedDevice(in: groups)
		NavigationStack(path: $path) {
			ZStack {
				switch mode {
					case .list:
						Group {
							if let selected {
								DeviceView(device: selected)
									.id(catalogue.group(selected.id)?.id ?? selected.id)
							} else {
								ContentUnavailableView("Select a Device", systemImage: category.symbol)
							}
						}
						.transition(.blurOpacity)
					case .table:
						Group {
							if groups.isEmpty {
								DevicesEmptyView(isFiltering: browser.isFiltering, clearFilters: browser.clearFilters)
							} else {
								DeviceTable(groups: groups, category: category)
							}
						}
						.toolbarTitleView(category.title)
						.transition(.blurOpacity)
					case .compare:
						CompareView(category: category)
							.toolbarTitleView("Compare")
							.toolbar {
								ToolbarItemGroup(placement: .primaryAction) {
									CompareAddMenu(category: category)
										.disabled(!browser.canCompareMore(for: category))
									CompareOptionsMenu(category: category)
								}
							}
							.transition(.blurOpacity)
				}
			}
			.animation(reduceMotion ? nil : .smooth(duration: 0.28), value: mode)
			.toolbar {
				DeviceModePicker(mode: $mode)
			}
			.modifier(DeviceListChrome(category: category, mode: mode, enabled: !hasListColumn))
			.navigationDestination(for: Route.self, destination: { DestinationView(route: $0) })
		}
		.haptic(.selection, trigger: mode)
		.onChange(of: selection) { _, newValue in
			guard case .device = newValue else { return }
			path = NavigationPath()
			if mode != .list { mode = .list }
		}
	}

	private func resolvedDevice(in groups: [DeviceGroup]) -> Device? {
		let currentDeviceID = catalogue.currentDevice?.id
		if case let .device(id) = selection, let group = catalogue.group(id), group.category == category.rawValue {
			if id != group.primary.id, let exact = group.variant(id: id) {
				return exact
			}
			return saved.preferredVariant(in: group, currentDeviceID: currentDeviceID)
		}
		return groups.first.map { saved.preferredVariant(in: $0, currentDeviceID: currentDeviceID) }
	}
}

private struct DeviceModePicker: ToolbarContent {
	@Binding var mode: DevicesMode

	var body: some ToolbarContent {
		ToolbarItem(placement: .navigation) {
			Picker("View", selection: $mode) {
				ForEach(DevicesMode.allCases) { option in
					Label(option.title, systemImage: option.symbol).tag(option)
				}
			}
			.pickerStyle(.segmented)
			.fixedSize()
		}
		#if os(iOS)
		.sharedBackgroundVisibility(.hidden)
		#endif
	}
}

/// The checkable rows of a menu. Only redrawn when the ticked one changes, which is left until the menu has closed:
/// redrawing rows while it's closing makes them flash.
private struct MenuChoices<Option: Hashable>: View, Equatable {
	let options: [Option]
	let checked: Option
	let title: (Option) -> String
	var symbol: ((Option) -> String)?
	let choose: (Option) -> Void

	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.checked == rhs.checked && lhs.options == rhs.options
	}

	var body: some View {
		ForEach(options, id: \.self) { option in
			Toggle(isOn: Binding {
				option == checked
			} set: { _ in
				choose(option)
			}) {
				if let symbol {
					Label(title(option), systemImage: symbol(option))
				} else {
					Text(title(option))
				}
			}
		}
	}
}

private extension View {
	/// Copies `value` across once a menu has had time to close.
	func followingAfterMenuCloses<Value: Equatable>(_ value: Value, into copy: Binding<Value>) -> some View {
		task(id: value) {
			try? await Task.sleep(for: .milliseconds(350))
			guard !Task.isCancelled else { return }
			copy.wrappedValue = value
		}
	}
}

private struct DeviceCategoryMenu: View {
	@Environment(Browser.self) private var browser
	@State private var checked = Defaults[.deviceCategory]

	var body: some View {
		Menu {
			MenuChoices(options: DeviceCategory.allCases, checked: checked, title: \.title, symbol: \.symbol) { category in
				browser.sidebarSelection = .category(category)
			}
			.equatable()
		} label: {
			// Every name takes up room, unseen, so the menu is always as wide as the longest one.
			// A menu that changes width as it closes glitches.
			ZStack {
				ForEach(DeviceCategory.allCases) { category in
					name(of: category).hidden()
				}
				name(of: browser.category)
			}
			.fixedSize()
		}
		.followingAfterMenuCloses(browser.category, into: $checked)
	}

	/// Not a Label: the toolbar would drop the name.
	private func name(of category: DeviceCategory) -> some View {
		HStack(spacing: 6) {
			Image(systemName: category.symbol)
			Text(category.title)
				.font(.headline)
		}
	}
}

private struct DeviceModeMenu: View {
	@Default(.devicesMode) private var mode
	@State private var checked = Defaults[.devicesMode]

	var body: some View {
		Menu {
			MenuChoices(options: DevicesMode.allCases, checked: checked, title: \.title, symbol: \.symbol) { option in
				mode = option
			}
			.equatable()
		} label: {
			// The VStack stops the glass menu glitching as the label changes.
			VStack {
				Image(systemName: mode.symbol)
			}
			.accessibilityElement()
			.accessibilityLabel(mode.title)
		}
		.followingAfterMenuCloses(mode, into: $checked)
	}
}

private struct DevicesEmptyView: View {
	let isFiltering: Bool
	let clearFilters: () -> Void

	var body: some View {
		ContentUnavailableView {
			Label("No Devices", systemImage: "magnifyingglass")
		} description: {
			Text("Nothing matches your search and filters.")
		} actions: {
			if isFiltering { Button("Clear Filters", action: clearFilters) }
		}
	}
}

private struct SortMenu: View {
	private static let options = [
		SpecComparator(rowID: "released", order: .reverse),
		SpecComparator(rowID: "released", order: .forward),
		SpecComparator(rowID: "name", order: .forward),
		SpecComparator(rowID: "name", order: .reverse),
	]

	@Environment(Browser.self) private var browser
	@State private var checked: SpecComparator?

	var body: some View {
		Menu("Sort By", systemImage: "arrow.up.arrow.down") {
			MenuChoices<SpecComparator?>(options: Self.options, checked: checked, title: title) { comparator in
				if let comparator { browser.sortOrder = [comparator] }
			}
			.equatable()
		}
		.followingAfterMenuCloses(browser.sortOrder.first, into: $checked)
	}

	private func title(_ comparator: SpecComparator?) -> String {
		switch (comparator?.rowID, comparator?.order) {
			case ("released", .reverse): "Newest First"
			case ("released", _): "Oldest First"
			case ("name", .forward): "Name (A–Z)"
			default: "Name (Z–A)"
		}
	}
}

private struct CompareOptionsMenu: View {
	@Environment(Browser.self) private var browser
	@Default(.differencesOnly) private var differencesOnly
	@Default(.showsAdvanced) private var showsAdvanced
	@Default(.highlightsBetter) private var highlightsBetter
	let category: DeviceCategory

	var body: some View {
		Menu("Options", systemImage: "ellipsis") {
			Toggle("Only Show Differences", isOn: $differencesOnly)
			Toggle("Show Advanced Specs", isOn: $showsAdvanced)
			Toggle("Highlight Better Values", isOn: $highlightsBetter)
			if !browser.comparedIDs(for: category).isEmpty {
				Divider()
				Button("Clear Comparison", systemImage: "xmark", role: .destructive) {
					browser.clearCompared(for: category)
				}
			}
		}
		#if os(iOS)
		.menuActionDismissBehavior(.disabled)
		#endif
		.haptic(.selection, trigger: differencesOnly)
		.haptic(.selection, trigger: showsAdvanced)
		.haptic(.selection, trigger: highlightsBetter)
	}
}

private struct FilterMenu: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	let category: DeviceCategory

	var body: some View {
		@Bindable var browser = browser
		let categoryDevices = catalogue.devices(in: category)
		let chipIDs = Set(categoryDevices.compactMap(\.chipID))
		Menu {
			Toggle("Devices I Own", systemImage: "checkmark.seal", isOn: $browser.ownedOnly)
			Menu("Year", systemImage: "calendar") {
				ForEach(Set(categoryDevices.compactMap(\.year)).sorted(by: >), id: \.self) { year in
					Toggle(String(year), isOn: membership(of: year, in: \.years))
				}
			}
			Menu("Chip", systemImage: "cpu") {
				ForEach(catalogue.parts(.chip).filter { chipIDs.contains($0.id) }) { chip in
					Toggle(chip.name, isOn: membership(of: chip.id, in: \.chips))
				}
			}
			Menu("Features", systemImage: "checklist") {
				ForEach(catalogue.properties.filter { $0.type == .boolean && $0.scope == .device && $0.applies(to: category.rawValue) }) { property in
					Toggle(property.label, isOn: membership(of: property.key, in: \.features))
				}
			}
			if browser.isFiltering {
				Divider()
				Button("Clear Filters", systemImage: "xmark", role: .destructive, action: browser.clearFilters)
			}
		} label: {
			Label("Filter", systemImage: browser.isFiltering ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease")
		}
		#if os(iOS)
		.menuActionDismissBehavior(.disabled)
		#endif
	}

	private func membership<Value>(of value: Value, in set: ReferenceWritableKeyPath<Browser, Set<Value>>) -> Binding<Bool> {
		Binding {
			browser[keyPath: set].contains(value)
		} set: { isOn in
			if isOn { browser[keyPath: set].insert(value) } else { browser[keyPath: set].remove(value) }
		}
	}
}
