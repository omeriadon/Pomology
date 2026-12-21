import Defaults
import SwiftUI

struct DeviceCategoryContentColumn: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Default(.devicesMode) private var mode
	let category: DeviceCategory

	var body: some View {
		@Bindable var browser = browser
		let devices = browser.results(in: catalogue, category: category)
		Group {
			if devices.isEmpty {
				DevicesEmptyView(isFiltering: browser.isFiltering, clearFilters: browser.clearFilters)
			} else {
				DeviceList(devices: devices, selection: $browser.detailSelection)
					// Starts each device type at the top of its list, without remaking the toolbar around it.
					.id(category)
			}
		}
		#if os(iOS)
		// Left out on Mac: the title becomes its own toolbar group, with a divider after it.
		.toolbarTitleView(category.title)
		#endif
		.toolbarTitleDisplayMode(.inline)
		.modifier(DeviceListChrome(category: category, mode: mode, enabled: true))
		.showsDevicesForCommands()
	}
}

/// The search field, filter and sort. Sits on the list column, or on the detail column when table and
/// compare fill the window without one.
struct DeviceListChrome: ViewModifier {
	@Environment(Browser.self) private var browser
	let category: DeviceCategory
	let mode: DevicesMode
	let enabled: Bool

	func body(content: Content) -> some View {
		if enabled {
			content
				// One search field for the whole window. A second one anywhere in the split view makes AppKit
				// throw "already contains an item with the identifier com.apple.SwiftUI.search".
				.searchable(
					text: mode == .compare ? browser.compareSearchBinding(for: category) : browser.searchBinding(for: category),
					prompt: Text(mode == .compare ? "Search specs" : "Name, chip, year or model")
				)
				.commandsSearchFocus()
				.toolbar {
					#if os(macOS)
						// Stays over the list in every mode, even with the list folded away.
						DeviceModePicker(placement: .primaryAction)
						ToolbarSpacer(.flexible, placement: .primaryAction)
					#endif
					ToolbarItem(placement: .primaryAction) {
						FilterMenu(category: category)
					}
					ToolbarSpacer(.fixed, placement: .primaryAction)
					ToolbarItem(placement: .primaryAction) {
						SortMenu()
					}
					#if os(macOS)
						// Here rather than on Compare itself. Buttons from a second column split the toolbar while the list is
						// folded away, and the Mac then draws a hard edge under it.
						if mode == .compare {
							ToolbarSpacer(.fixed, placement: .primaryAction)
							CompareButtons(category: category)
						}
					#endif
				}
		} else {
			content
		}
	}
}

struct CompareButtons: ToolbarContent {
	@Environment(Browser.self) private var browser
	let category: DeviceCategory

	var body: some ToolbarContent {
		ToolbarItemGroup(placement: .primaryAction) {
			CompareAddMenu(category: category)
				.disabled(!browser.canCompareMore(for: category))
			CompareOptionsMenu(category: category)
		}
	}
}

struct DeviceModePicker: ToolbarContent {
	@Default(.devicesMode) private var mode
	let placement: ToolbarItemPlacement

	var body: some ToolbarContent {
		ToolbarItem(placement: placement) {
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
