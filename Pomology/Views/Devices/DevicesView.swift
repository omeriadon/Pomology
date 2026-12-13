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
		.navigationTitle(category.title)
		.toolbarTitleDisplayMode(.inline)
		.searchable(text: $browser.search, prompt: Text("Name, chip or colour"))
		.toolbar {
			ToolbarItemGroup(placement: .primaryAction) {
				FilterMenu(category: category)
				SortMenu()
			}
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
						DeviceTable(groups: groups, category: category)
							.navigationTitle(category.title)
							.toolbarTitleDisplayMode(.inline)
							.transition(.blurOpacity)
					case .compare:
						CompareView(category: category)
							.navigationTitle("Compare")
							.toolbarTitleDisplayMode(.inline)
							.searchable(text: $browser.compareSearch, prompt: Text("Search specs"))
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
		.sharedBackgroundVisibility(.hidden)
	}
}

/// A menu redraws its rows if what it shows changes while it's closing, which looks like a flash.
/// So wait until it's gone before changing anything.
private func afterMenuCloses(_ change: @escaping () -> Void) {
	Task {
		try? await Task.sleep(for: .milliseconds(350))
		change()
	}
}

private struct DeviceCategoryMenu: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(Browser.self) private var browser

	var body: some View {
		Menu {
			Picker("Device Type", selection: Binding {
				browser.category
			} set: { category in
				afterMenuCloses {
					withAnimation(reduceMotion ? nil : .smooth(duration: 0.28)) {
						browser.sidebarSelection = .category(category)
					}
				}
			}) {
				ForEach(DeviceCategory.allCases) { category in
					Label(category.title, systemImage: category.symbol).tag(category)
				}
			}
			.pickerStyle(.inline)
		} label: {
			// Not a Label: the toolbar would drop the name.
			HStack(spacing: 6) {
				Image(systemName: browser.category.symbol)
					.contentTransition(.symbolEffect(.replace))
				Text(browser.category.title)
					.font(.caption)
			}
			.fixedSize()
		}
	}
}

private struct DeviceModeMenu: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Default(.devicesMode) private var mode

	var body: some View {
		Menu {
			Picker("View", selection: Binding {
				mode
			} set: { option in
				afterMenuCloses {
					withAnimation(reduceMotion ? nil : .smooth(duration: 0.28)) { mode = option }
				}
			}) {
				ForEach(DevicesMode.allCases) { option in
					Label(option.title, systemImage: option.symbol).tag(option)
				}
			}
			.pickerStyle(.inline)
		} label: {
			Label(mode.title, systemImage: mode.symbol)
				.labelStyle(.iconOnly)
				.contentTransition(.symbolEffect(.replace))
		}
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
	@Environment(Browser.self) private var browser

	var body: some View {
		Menu("Sort By", systemImage: "arrow.up.arrow.down") {
			sortOption("Newest First", rowID: "released", order: .reverse)
			sortOption("Oldest First", rowID: "released", order: .forward)
			sortOption("Name (A–Z)", rowID: "name", order: .forward)
			sortOption("Name (Z–A)", rowID: "name", order: .reverse)
		}
	}

	private func sortOption(_ title: String, rowID: String, order: SortOrder) -> some View {
		let comparator = SpecComparator(rowID: rowID, order: order)
		return Toggle(title, isOn: Binding {
			browser.sortOrder.first == comparator
		} set: { isOn in
			if isOn { afterMenuCloses { browser.sortOrder = [comparator] } }
		})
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
