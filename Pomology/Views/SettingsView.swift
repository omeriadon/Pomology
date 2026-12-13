import SwiftData
import SwiftUI

struct SettingsView: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.modelContext) private var context
	@Query private var saved: [SavedDevice]
	@AppStorage(Setting.devicesMode) private var devicesMode = DevicesMode.list
	@AppStorage(Setting.showsAdvanced) private var showsAdvanced = false
	@AppStorage(Setting.theme) private var theme = Theme.system
	@AppStorage(Setting.isTranslucent) private var isTranslucent = true
	@AppStorage(Setting.units) private var units = UnitSystem.metric
	@AppStorage(Setting.differencesOnly) private var differencesOnly = true
	@AppStorage(Setting.highlightsBetter) private var highlightsBetter = true
	@AppStorage(Setting.showsRail) private var showsRail = true
	@AppStorage(Setting.showsWikipedia) private var showsWikipedia = true
	@AppStorage(Setting.haptics) private var haptics = true
	@State private var confirmsClearing = false

	var body: some View {
		Form {
			Section("General") {
				Picker("View Devices As", selection: $devicesMode) {
					ForEach(DevicesMode.allCases) { Text($0.title).tag($0) }
				}
				Toggle("Show Advanced Specs", isOn: $showsAdvanced)
				Picker("Units", selection: $units) {
					ForEach(UnitSystem.allCases) { Text($0.title).tag($0) }
				}
			}
			Section("Appearance") {
				Picker("Theme", selection: $theme) {
					ForEach(Theme.allCases) { Text($0.title).tag($0) }
				}
				#if os(macOS)
				Toggle("Translucent Windows", isOn: $isTranslucent)
				#endif
			}
			Section("Compare") {
				Toggle("Only Show Differences", isOn: $differencesOnly)
				Toggle("Highlight the Better Value", isOn: $highlightsBetter)
			}
			Section("Device Pages") {
				Toggle("Section Shortcuts", isOn: $showsRail)
				Toggle("Wikipedia Paragraph", isOn: $showsWikipedia)
			}
			#if os(iOS)
			Section("Feel") {
				Toggle("Haptics", isOn: $haptics)
			}
			#endif
			Section("Data") {
				LabeledContent("Devices") { Text(catalogue.devices.count, format: .number).monospaced() }
				LabeledContent("Parts") { Text(catalogue.parts.count, format: .number).monospaced() }
				Button("Clear Bookmarks", role: .destructive) { confirmsClearing = true }
					.disabled(!saved.contains(where: \.isBookmarked))
					.confirmationDialog("Clear all bookmarks?", isPresented: $confirmsClearing) {
						Button("Clear Bookmarks", role: .destructive) {
							for device in saved where device.isBookmarked { device.isBookmarked = false }
						}
					}
			}
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
		.formStyle(.grouped)
		.navigationTitle("Settings")
		.toolbarTitleDisplayMode(.inline)
	}
}
