import Defaults
import SwiftUI

struct SettingsView: View {
	var body: some View {
		Form {
			GeneralSettingsSection()
			CatalogueSettingsSection()
			NotificationsSettingsSection()
			ListsSettingsSection()
			DevicePagesSettingsSection()
			#if os(iOS)
				HapticsSettingsSection()
			#endif
			ClearBookmarksSection()
			#if DEBUG
				SpotlightDebugSection()
			#endif
		}
		.scrollContentBackground(.hidden)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.formStyle(.grouped)
		.toolbarTitleView("Settings")
		.toolbarTitleDisplayMode(.inline)
	}
}

#if os(iOS)
	private struct HapticsSettingsSection: View {
		@Default(.haptics) private var haptics

		var body: some View {
			Section("Feel") {
				SettingsToggle("Haptics", isOn: $haptics)
			}
		}
	}
#endif
