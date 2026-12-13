import SwiftData
import SwiftUI

struct SettingsView: View {
	var body: some View {
		Form {
			GeneralSettingsSection()
			ThemeSettingsSection()
			CompareSettingsSection()
			DevicePagesSettingsSection()
			#if os(iOS)
			HapticsSettingsSection()
			#endif
			ClearBookmarksSection()
		}
		.scrollContentBackground(.hidden)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.formStyle(.grouped)
		.navigationTitle("Settings")
		.toolbarTitleDisplayMode(.inline)
	}
}

#if os(macOS)
struct MacSettingsView: View {
	var body: some View {
		TabView {
			Tab("General", systemImage: "gearshape") {
				Form {
					GeneralSettingsSection()
					ThemeSettingsSection()
					ClearBookmarksSection()
				}
				.formStyle(.grouped)
				.scrollContentBackground(.hidden)
				.scrollEdgeEffectStyle(.soft, for: .all)
			}
			Tab("Compare", systemImage: "square.split.2x1") {
				Form {
					CompareSettingsSection()
				}
				.formStyle(.grouped)
				.scrollContentBackground(.hidden)
				.scrollEdgeEffectStyle(.soft, for: .all)
			}
			Tab("Device Pages", systemImage: "doc.text") {
				Form {
					DevicePagesSettingsSection()
				}
				.formStyle(.grouped)
				.scrollContentBackground(.hidden)
				.scrollEdgeEffectStyle(.soft, for: .all)
			}
		}
		.frame(width: 460, height: 380)
	}
}
#endif

private struct GeneralSettingsSection: View {
	@AppStorage(Setting.devicesMode) private var devicesMode = DevicesMode.list
	@AppStorage(Setting.showsAdvanced) private var showsAdvanced = false
	@AppStorage(Setting.units) private var units = UnitSystem.metric

	var body: some View {
		Section("General") {
			Picker("View Devices As", selection: $devicesMode) {
				ForEach(DevicesMode.allCases) { Text($0.title).tag($0) }
			}
			Toggle("Show Advanced Specs", isOn: $showsAdvanced)
			Picker("Units", selection: $units) {
				ForEach(UnitSystem.allCases) { Text($0.title).tag($0) }
			}
		}
	}
}

private struct ThemeSettingsSection: View {
	@AppStorage(Setting.theme) private var theme = Theme.system

	var body: some View {
		Section("Appearance") {
			Picker("Theme", selection: $theme) {
				ForEach(Theme.allCases) { Text($0.title).tag($0) }
			}
		}
	}
}

private struct CompareSettingsSection: View {
	@AppStorage(Setting.differencesOnly) private var differencesOnly = true
	@AppStorage(Setting.highlightsBetter) private var highlightsBetter = true

	var body: some View {
		Section("Compare") {
			Toggle("Only Show Differences", isOn: $differencesOnly)
			Toggle("Highlight the Better Value", isOn: $highlightsBetter)
		}
	}
}

private struct DevicePagesSettingsSection: View {
	@AppStorage(Setting.showsRail) private var showsRail = true
	@AppStorage(Setting.showsWikipedia) private var showsWikipedia = true

	var body: some View {
		Section("Device Pages") {
			Toggle("Section Shortcuts", isOn: $showsRail)
			Toggle("Wikipedia Paragraph", isOn: $showsWikipedia)
		}
	}
}

#if os(iOS)
private struct HapticsSettingsSection: View {
	@AppStorage(Setting.haptics) private var haptics = true

	var body: some View {
		Section("Feel") {
			Toggle("Haptics", isOn: $haptics)
		}
	}
}
#endif

private struct ClearBookmarksSection: View {
	@Query private var saved: [SavedDevice]
	@State private var confirmsClearing = false

	var body: some View {
		Section {
			Button("Clear Bookmarks", role: .destructive) { confirmsClearing = true }
				.disabled(!saved.contains(where: \.isBookmarked))
				.confirmationDialog("Clear all bookmarks?", isPresented: $confirmsClearing) {
					Button("Clear Bookmarks", role: .destructive) {
						for device in saved where device.isBookmarked { device.isBookmarked = false }
					}
				}
		}
	}
}
