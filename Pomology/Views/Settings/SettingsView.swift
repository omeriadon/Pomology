import Defaults
import SwiftUI
import UserNotifications

struct SettingsView: View {
	@Default(.specVisibilityMode) private var specVisibilityMode
	private var push: PushManager { PushManager.shared }

	var body: some View {
		Form {
			GeneralSettingsSection()

			Section {
				NavigationLink {
					NotificationsSettingsView()
				} label: {
					SettingsLinkRow(
						title: "Notifications",
						symbol: "bell.fill",
						detail: notificationsSummary
					)
				}

				CatalogueDownloadsLink()

				NavigationLink {
					SpecVisibilityView()
				} label: {
					SettingsLinkRow(
						title: "Customise Visible Specs",
						symbol: "eye.fill",
						detail: specVisibilityMode.title
					)
				}

				NavigationLink {
					ListsSettingsView()
				} label: {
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
				SpotlightDebugSection()
			#endif
		}
		.scrollContentBackground(.hidden)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.formStyle(.grouped)
		.toolbarTitleView("Settings")
		.toolbarTitleDisplayMode(.inline)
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

private struct ListsSettingsView: View {
	var body: some View {
		Form {
			ListsSettingsSection()
		}
		.formStyle(.grouped)
		.scrollContentBackground(.hidden)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.navigationTitle("Lists")
		.toolbarTitleView("Lists")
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
