import Defaults
import SwiftUI
import UserNotifications

struct SettingsView: View {
	private var push: PushManager { PushManager.shared }

	var body: some View {
		Form {
			GeneralSettingsSection()

			Section {
				NavigationLink(value: Route.settingsPage(.notifications)) {
					SettingsLinkRow(
						title: "Notifications",
						symbol: "bell.fill",
						detail: notificationsSummary
					)
				}

				CatalogueDownloadsLink()

				NavigationLink(value: Route.settingsPage(.lists)) {
					SettingsLinkRow(
						title: "Lists",
						symbol: "list.bullet",
						detail: nil
					)
				}
			}

			#if os(iOS)
				HapticsSettingsSection()
			#endif
			ClearBookmarksSection()
			#if DEBUG
				if #available(iOS 27.3, macOS 27.3, *) {
					SpotlightDebugSection()
				}
			#endif
		}
		.scrollContentBackground(.hidden)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.formStyle(.grouped)
		.toolbarTitleView("Settings")
		.toolbarTitleDisplayMode(.inline)
		.revealsRows(on: .general)
		.task { await push.refreshAuthorizationStatus() }
	}

	private var notificationsSummary: String? {
		switch push.authorizationStatus {
			case .authorized, .provisional:
				push.selectedTopics.isEmpty ? "Off" : nil
			case .denied:
				"Disabled"
			default:
				"Off"
		}
	}
}

private struct SettingsLinkRow: View {
	let title: String
	let symbol: String
	let detail: String?

	var body: some View {
		HStack(spacing: 12) {
			Image(systemName: symbol)
				.font(.body.weight(.semibold))
				.foregroundStyle(Color.onAccent)
				.frame(width: 30, height: 30)
				.background {
					RoundedRectangle(cornerRadius: 8, style: .continuous)
						.fill(Color.appAccent.gradient)
				}
				.accessibilityHidden(true)
			Text(title)
			Spacer(minLength: 8)
			if let detail {
				Text(detail)
					.foregroundStyle(.secondary)
			}
		}
	}
}

struct ListsSettingsView: View {
	var body: some View {
		Form {
			ListsSettingsSection()
		}
		.formStyle(.grouped)
		.scrollContentBackground(.hidden)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.navigationTitle("Lists")
		.toolbarTitleView("Lists")
		.revealsRows(on: .lists)
	}
}

#if os(iOS)
	private struct HapticsSettingsSection: View {
		@Default(.haptics) private var haptics

		var body: some View {
			Section("Feel") {
				SettingsToggle(String(localized: "Haptics"), isOn: $haptics)
					.findable(.haptics)
			}
		}
	}
#endif
