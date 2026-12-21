import Defaults
import SwiftUI

/// The Devices tab in narrow windows. Wide windows pick the device type in the sidebar.
struct DevicesView: View {
	private var leadingPlacement: ToolbarItemPlacement {
		#if os(iOS)
			.topBarLeading
		#else
			.navigation
		#endif
	}

	private var trailingPlacement: ToolbarItemPlacement {
		#if os(iOS)
			.topBarTrailing
		#else
			.primaryAction
		#endif
	}

	/// Reads no state, so switching device type or mode never replaces what the menus belong to.
	var body: some View {
		DevicesContent()
			.requiresCatalogue(["devices"], title: "Devices")
			.toolbarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: leadingPlacement) {
					DeviceCategoryMenu()
				}
				ToolbarSpacer(.fixed, placement: leadingPlacement)
				ToolbarItem(placement: leadingPlacement) {
					DeviceModeMenu()
				}
				ToolbarItem(placement: trailingPlacement) {
					DevicesFilterOrAdd()
				}
				ToolbarSpacer(.fixed, placement: trailingPlacement)
				ToolbarItem(placement: trailingPlacement) {
					DevicesSortOrOptions()
				}
			}
	}
}

private struct DevicesContent: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Default(.devicesMode) private var mode

	var body: some View {
		let category = browser.category
		let devices = browser.results(in: catalogue, category: category)
		ZStack {
			ZStack {
				switch mode {
					case .list:
						deviceContent(devices) { DeviceList(devices: devices) }
							.transition(.blurOpacity)
					case .table:
						deviceContent(devices) { DeviceTable(devices: devices, category: category) }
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
			text: mode == .compare ? browser.compareSearchBinding(for: category) : browser.searchBinding(for: category),
			prompt: Text(mode == .compare ? "Search specs" : "Name, chip, year or model")
		)
		.commandsSearchFocus()
		.showsDevicesForCommands()
		.haptic(.selection, trigger: category)
		.haptic(.selection, trigger: mode)
	}

	@ViewBuilder private func deviceContent(_ devices: [Device], @ViewBuilder content: () -> some View) -> some View {
		if devices.isEmpty {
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
