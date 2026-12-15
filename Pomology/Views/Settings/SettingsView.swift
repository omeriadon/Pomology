import Defaults
import SwiftData
import SwiftUI

struct SettingsView: View {
	var body: some View {
		Form {
			GeneralSettingsSection()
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
		.keepsScrollPosition("root.settings")
		.toolbarTitleView("Settings")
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
	@Default(.showsAdvanced) private var showsAdvanced
	@Default(.units) private var units

	var body: some View {
		Section("General") {
			Toggle("Show Advanced Specs", isOn: $showsAdvanced)
			Picker("Units", selection: $units) {
				ForEach(UnitSystem.allCases) { Text($0.title).tag($0) }
			}
		}
	}
}

private struct CompareSettingsSection: View {
	@Default(.differencesOnly) private var differencesOnly
	@Default(.highlightsBetter) private var highlightsBetter

	var body: some View {
		Section("Compare") {
			Toggle("Only Show Differences", isOn: $differencesOnly)
			Toggle("Highlight the Better Value", isOn: $highlightsBetter)
		}
	}
}

private struct DevicePagesSettingsSection: View {
	@Default(.showsRail) private var showsRail
	@Default(.showsWikipedia) private var showsWikipedia

	var body: some View {
		Section("Device Pages") {
			Toggle("Section Shortcuts", isOn: $showsRail)
			Toggle("Wikipedia Paragraph", isOn: $showsWikipedia)
		}
	}
}

#if os(iOS)
	private struct HapticsSettingsSection: View {
		@Default(.haptics) private var haptics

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
