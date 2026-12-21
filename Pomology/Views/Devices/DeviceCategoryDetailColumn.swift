import Defaults
import SwiftUI

struct DeviceCategoryDetailColumn: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Default(.devicesMode) private var mode
	@State private var path = NavigationPath()
	let category: DeviceCategory
	/// False when table or compare fill the window, so this column also carries the search and filter.
	var hasListColumn = true

	var body: some View {
		@Bindable var browser = browser
		let devices = browser.results(in: catalogue, category: category)
		let location = browser.location
		let selected = resolvedDevice(location.route, in: devices)
		NavigationStack(path: $path) {
			ZStack {
				switch mode {
					case .list:
						Group {
							if let selected {
								DeviceView(device: selected)
									.showsDeviceForCommands(selected)
							} else {
								ContentUnavailableView("Select a Device", systemImage: category.symbol)
							}
						}
						.transition(.blurOpacity)
					case .table:
						Group {
							if devices.isEmpty {
								DevicesEmptyView(isFiltering: browser.isFiltering, clearFilters: browser.clearFilters)
							} else {
								DeviceTable(devices: devices, category: category)
							}
						}
						.toolbarTitleView(category.title)
						.transition(.blurOpacity)
					case .compare:
						CompareView(category: category)
							.toolbarTitleView("Compare")
						#if os(iOS)
							.toolbar { CompareButtons(category: category) }
						#endif
							.transition(.blurOpacity)
				}
			}
			#if os(iOS)
			.animation(reduceMotion ? nil : .smooth(duration: 0.28), value: mode)
			.toolbar { DeviceModePicker(placement: .navigation) }
			#endif
			.modifier(DeviceListChrome(category: category, mode: mode, enabled: !hasListColumn))
			.navigationDestination(for: Route.self, destination: { DestinationView(route: $0) })
		}
		.showsDevicesForCommands()
		.haptic(.selection, trigger: mode)
		.onChange(of: location) { old, new in
			guard case .device = new.route else { return }
			if !path.isEmpty { path = NavigationPath() }
			// Picking another type in the sidebar also changes the device, but keeps the table or comparison open.
			if mode != .list, old.destination == new.destination { mode = .list }
		}
	}

	private func resolvedDevice(_ route: Route?, in devices: [Device]) -> Device? {
		if case let .device(id) = route, let device = catalogue.device(id), device.category == category.rawValue {
			return device
		}
		return devices.first
	}
}
