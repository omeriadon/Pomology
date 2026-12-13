import SwiftData
import SwiftUI

struct DeviceCategoriesView: View {
	@Environment(\.catalogue) private var catalogue

	var body: some View {
		List(DeviceCategory.allCases) { category in
			NavigationLink(value: Route.category(category)) {
				LabeledContent {
					Text(catalogue.groups(in: category).count, format: .number)
						.monospaced()
				} label: {
					Label(category.title, systemImage: category.symbol)
				}
			}
		}
		.scrollContentBackground(.hidden)
		.listStyle(.inset)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.navigationTitle("Devices")
		.toolbarTitleDisplayMode(.inline)
	}
}

struct DevicesView: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Query private var saved: [SavedDevice]
	@AppStorage(Setting.devicesMode) private var mode = DevicesMode.list
	@AppStorage(Setting.showsAdvanced) private var showsAdvanced = false
	@AppStorage(Setting.differencesOnly) private var differencesOnly = true
	@AppStorage(Setting.highlightsBetter) private var highlightsBetter = true
	let category: DeviceCategory

	var body: some View {
		@Bindable var browser = browser
		let groups = browser.results(in: catalogue, saved: saved, category: category)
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
		.animation(reduceMotion ? nil : .smooth(duration: 0.28), value: mode)
		.navigationTitle(category.title)
		.toolbarTitleDisplayMode(.inline)
		.searchable(
			text: mode == .compare ? $browser.compareSearch : $browser.search,
			prompt: Text(mode == .compare ? "Search specs" : "Name, chip or colour")
		)
		.haptic(.selection, trigger: mode)
		.haptic(.selection, trigger: showsAdvanced)
		.haptic(.selection, trigger: differencesOnly)
		.haptic(.selection, trigger: highlightsBetter)
		.toolbar {
			DeviceModePicker(mode: $mode)

			ToolbarItemGroup(placement: .primaryAction) {
				if mode == .compare {
					CompareAddMenu(category: category)
						.disabled(!browser.canCompareMore(for: category))
					CompareOptionsMenu(
						category: category,
						differencesOnly: $differencesOnly,
						showsAdvanced: $showsAdvanced,
						highlightsBetter: $highlightsBetter
					)
				} else {
					FilterMenu(category: category)
					DeviceListOptionsMenu(showsAdvanced: $showsAdvanced)
				}
			}
		}
	}

	@ViewBuilder private func deviceContent<Content: View>(_ groups: [DeviceGroup], @ViewBuilder content: () -> Content) -> some View {
		if groups.isEmpty {
			DevicesEmptyView(isFiltering: browser.isFiltering, clearFilters: browser.clearFilters)
		} else {
			content()
		}
	}
}

struct DeviceCategoryContentColumn: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Query private var saved: [SavedDevice]
	@AppStorage(Setting.showsAdvanced) private var showsAdvanced = false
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
		.haptic(.selection, trigger: showsAdvanced)
		.toolbar {
			ToolbarItemGroup(placement: .primaryAction) {
				FilterMenu(category: category)
				DeviceListOptionsMenu(showsAdvanced: $showsAdvanced)
			}
		}
	}
}

struct DeviceCategoryDetailColumn: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Query private var saved: [SavedDevice]
	@AppStorage(Setting.devicesMode) private var mode = DevicesMode.list
	@AppStorage(Setting.showsAdvanced) private var showsAdvanced = false
	@AppStorage(Setting.differencesOnly) private var differencesOnly = true
	@AppStorage(Setting.highlightsBetter) private var highlightsBetter = true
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
								CompareOptionsMenu(
									category: category,
									differencesOnly: $differencesOnly,
									showsAdvanced: $showsAdvanced,
									highlightsBetter: $highlightsBetter
								)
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
		.haptic(.selection, trigger: showsAdvanced)
		.haptic(.selection, trigger: differencesOnly)
		.haptic(.selection, trigger: highlightsBetter)
		.onChange(of: selection) { _, newValue in
			guard case .device = newValue else { return }
			path = NavigationPath()
			if mode != .list { mode = .list }
		}
	}

	private func resolvedDevice(in groups: [DeviceGroup]) -> Device? {
		let currentDeviceID = catalogue.currentDevice?.id
		if case .device(let id) = selection, let group = catalogue.group(id), group.category == category.rawValue {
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

private struct DeviceListOptionsMenu: View {
	@Environment(Browser.self) private var browser
	@Binding var showsAdvanced: Bool

	var body: some View {
		Menu("Options", systemImage: "ellipsis") {
			Toggle("Show Advanced Specs", isOn: $showsAdvanced)
			Menu("Sort By", systemImage: "arrow.up.arrow.down") {
				sortOption("Newest First", rowID: "released", order: .reverse)
				sortOption("Oldest First", rowID: "released", order: .forward)
				sortOption("Name (A–Z)", rowID: "name", order: .forward)
				sortOption("Name (Z–A)", rowID: "name", order: .reverse)
			}
		}
		#if os(iOS)
		.menuActionDismissBehavior(.disabled)
		#endif
	}

	private func sortOption(_ title: String, rowID: String, order: SortOrder) -> some View {
		let comparator = SpecComparator(rowID: rowID, order: order)
		return Toggle(title, isOn: Binding {
			browser.sortOrder.first == comparator
		} set: { isOn in
			if isOn { browser.sortOrder = [comparator] }
		})
	}
}

private struct CompareOptionsMenu: View {
	@Environment(Browser.self) private var browser
	let category: DeviceCategory
	@Binding var differencesOnly: Bool
	@Binding var showsAdvanced: Bool
	@Binding var highlightsBetter: Bool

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
