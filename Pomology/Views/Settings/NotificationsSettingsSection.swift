import Defaults
import SwiftUI
import UserNotifications

struct NotificationsSettingsSection: View {
	@Default(.notifyEventConfirmed) private var notifyConfirmed
	@Default(.notifyEventReminders) private var notifyReminders
	@Default(.notifyEventLive) private var notifyLive
	@Default(.liveActivitiesEnabled) private var liveActivitiesEnabled
	private var push: PushManager { PushManager.shared }

	var body: some View {
		Section {
			if push.authorizationStatus == .authorized || push.authorizationStatus == .provisional {
				SettingsToggle("Confirmed Events", isOn: $notifyConfirmed)
				SettingsToggle("Event Reminders", isOn: $notifyReminders)
				SettingsToggle("Live Event Updates", isOn: $notifyLive)
				#if os(iOS)
					SettingsToggle("Live Activities", isOn: $liveActivitiesEnabled)
				#endif
			} else if push.authorizationStatus == .denied {
				LabeledContent("Notifications", value: "Disabled in System Settings")
					.foregroundStyle(.secondary)
			} else {
				Button("Enable Event Notifications") {
					Task { await push.requestAuthorization() }
				}
			}
		} header: {
			Text("Event Notifications")
		} footer: {
			Text(push.registrationState.description)
		}
		.onChange(of: notifyConfirmed) { Task { await push.syncRegistration() } }
		.onChange(of: notifyReminders) { Task { await push.syncRegistration() } }
		.onChange(of: notifyLive) { Task { await push.syncRegistration() } }
		.onChange(of: liveActivitiesEnabled) { Task { await push.syncRegistration() } }
		.task { await push.refreshAuthorizationStatus() }
	}
}
