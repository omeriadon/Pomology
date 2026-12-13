import SwiftData
import SwiftUI

struct DevicesView: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Query private var saved: [SavedDevice]
	@AppStorage(Setting.showsTable) private var showsTable = false
	@AppStorage(Setting.showsAdvanced) private var showsAdvanced = false
	#if os(iOS)
	@State private var showsSettings = false
	#endif

	var body: some View {
		@Bindable var browser = browser
		let devices = browser.results(in: catalogue, saved: saved)
		Group {
			if devices.isEmpty {
				ContentUnavailableView {
					Label("No Devices", systemImage: "magnifyingglass")
				} description: {
					Text("Nothing matches your search and filters.")
				} actions: {
					if browser.isFiltering { Button("Clear Filters", action: browser.clearFilters) }
				}
			} else if showsTable {
				DeviceTable(devices: devices)
			} else {
				DeviceList(devices: devices)
			}
		}
		.navigationTitle("Devices")
		.searchable(text: $browser.search, prompt: "Name, chip or colour")
		.haptic(.selection, trigger: showsTable)
		.haptic(.selection, trigger: showsAdvanced)
		.toolbar {
			#if os(iOS)
			ToolbarItem(placement: .topBarLeading) {
				Button("Settings", systemImage: "gearshape") { showsSettings = true }
			}
			#endif
			ToolbarItem {
				Picker("View", selection: $showsTable) {
					Label("List", systemImage: "list.bullet").tag(false)
					Label("Table", systemImage: "tablecells").tag(true)
				}
				.pickerStyle(.segmented)
			}
			ToolbarItem {
				Toggle("Advanced", systemImage: "slider.horizontal.3", isOn: $showsAdvanced)
					.help("Show more specs in the list, table and Compare")
			}
			ToolbarItem { FilterMenu() }
		}
		#if os(iOS)
		.sheet(isPresented: $showsSettings) {
			NavigationStack {
				SettingsView()
					.toolbar {
						ToolbarItem(placement: .confirmationAction) {
							Button("Done", systemImage: "checkmark") { showsSettings = false }
						}
					}
			}
		}
		#endif
	}
}

private struct FilterMenu: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser

	var body: some View {
		@Bindable var browser = browser
		Menu {
			Toggle("Devices I Own", systemImage: "checkmark.seal", isOn: $browser.ownedOnly)
			Menu("Year", systemImage: "calendar") {
				ForEach(Set(catalogue.devices.compactMap(\.year)).sorted(by: >), id: \.self) { year in
					Toggle(String(year), isOn: membership(of: year, in: \.years))
				}
			}
			Menu("Chip", systemImage: "cpu") {
				ForEach(catalogue.parts(.chip).filter { !catalogue.devices(using: $0).isEmpty }) { chip in
					Toggle(chip.name, isOn: membership(of: chip.id, in: \.chips))
				}
			}
			Menu("Features", systemImage: "checklist") {
				ForEach(catalogue.properties.filter { $0.type == .boolean && $0.scope == .device && catalogue.isInUse($0) }) { property in
					Toggle(property.label, isOn: membership(of: property.key, in: \.features))
				}
			}
			if browser.isFiltering {
				Divider()
				Button("Clear Filters", systemImage: "xmark", role: .destructive, action: browser.clearFilters)
			}
		} label: {
			Label("Filter", systemImage: browser.isFiltering ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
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
