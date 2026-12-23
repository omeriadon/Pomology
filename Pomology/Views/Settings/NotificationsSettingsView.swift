import Defaults
import SwiftUI
import UserNotifications

/// Full Notifications settings page, pushed from Settings on iOS and shown as its own tab on macOS.
struct NotificationsSettingsView: View {
	@Default(.notifyLeadershipChanges) private var notifyLeadershipChanges
	@Default(.notifyEventReminderOffsets) private var eventOffsets
	@Default(.notifyPressReleaseOffsets) private var pressReleaseOffsets
	@Default(.notifyAvailabilityOffsets) private var availabilityOffsets
	@Default(.notifyOSLevels) private var osLevels
	@Default(.liveActivitiesEnabled) private var liveActivitiesEnabled
	@State private var expandsEventReminders = false

	private var push: PushManager { PushManager.shared }

	private var isAuthorised: Bool {
		push.authorizationStatus == .authorized || push.authorizationStatus == .provisional
	}

	var body: some View {
		Form {
			if !isAuthorised {
				authorisationSection
			} else {
				appleEventsSection
				pressReleasesSection
				deviceAvailabilitySection
				osReleasesSection
				leadershipSection
			}
		}
		.formStyle(.grouped)
		.scrollContentBackground(.hidden)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.navigationTitle("Notifications")
		.toolbarTitleView("Notifications")
		.onChange(of: notifyLeadershipChanges) { sync() }
		.onChange(of: eventOffsets) { sync() }
		.onChange(of: pressReleaseOffsets) { sync() }
		.onChange(of: availabilityOffsets) { sync() }
		.onChange(of: osLevels) { sync() }
		.onChange(of: liveActivitiesEnabled) { sync() }
		.task { await push.refreshAuthorizationStatus() }
	}

	private var authorisationSection: some View {
		Section {
			if push.authorizationStatus == .denied {
				LabeledContent("Notifications", value: "Disabled in System Settings")
					.foregroundStyle(.secondary)
			} else {
				Button("Enable Notifications") {
					Task { await push.requestAuthorization() }
				}
			}
		} footer: {
			Text("Get notified about upcoming Apple events, press releases, device availability, OS betas and leadership changes.")
		}
	}

	private var appleEventsSection: some View {
		Section {
			DisclosureGroup(isExpanded: $expandsEventReminders) {
				ForEach(EventReminderOffset.allCases) { offset in
					SettingsToggle(offset.title, isOn: eventOffsetBinding(offset))
				}
			} label: {
				HStack {
					Text("Event Reminders")
					Spacer(minLength: 8)
					Text(eventRemindersSummary)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
			}
			#if os(iOS)
				SettingsToggle(String(localized: "Live Activities"), isOn: $liveActivitiesEnabled)
			#endif
		} header: {
			Text("Apple Events")
		} footer: {
			Text("When any event reminder is on, you'll also be notified as soon as an Apple event is confirmed.")
		}
	}

	private var pressReleasesSection: some View {
		Section {
			ForEach(ReleaseReminderOffset.allCases) { offset in
				SettingsToggle(offset.title, isOn: pressReleaseOffsetBinding(offset))
			}
		} header: {
			Text("Product Releases")
		} footer: {
			Text("When either option is on, you'll also be notified whenever a press release is confirmed.")
		}
	}

	private var deviceAvailabilitySection: some View {
		Section {
			ForEach(ReleaseReminderOffset.allCases) { offset in
				SettingsToggle(offset.title, isOn: availabilityOffsetBinding(offset))
			}
		} header: {
			Text("Device Availability")
		} footer: {
			Text("Notifies you when newly announced devices are about to become publicly available.")
		}
	}

	private var osReleasesSection: some View {
		Section {
			ForEach(BetaTimeline.Platform.allCases) { platform in
				Picker(platform.rawValue, selection: osLevelBinding(for: platform)) {
					ForEach(OSNotificationLevel.allCases) { level in
						Text(level.title).tag(level)
					}
				}
			}
		} header: {
			Text("OS Releases & Betas")
		} footer: {
			Text("Choose whether each platform notifies for public releases only, public betas as well, or developer betas too.")
		}
	}

	private var leadershipSection: some View {
		Section {
			SettingsToggle(String(localized: "Leadership Changes"), isOn: $notifyLeadershipChanges)
		} header: {
			Text("Apple Leadership")
		} footer: {
			Text(push.registrationState.description)
		}
	}

	private var eventRemindersSummary: String {
		let ordered = EventReminderOffset.allCases.filter { eventOffsets.contains($0) }
		if ordered.isEmpty { return "Off" }
		if ordered.count <= 3 {
			return ordered.map(\.shortTitle).joined(separator: ", ")
		}
		return "\(ordered.count) reminders"
	}

	private func eventOffsetBinding(_ offset: EventReminderOffset) -> Binding<Bool> {
		Binding {
			eventOffsets.contains(offset)
		} set: { isOn in
			if isOn {
				eventOffsets.insert(offset)
			} else {
				eventOffsets.remove(offset)
			}
		}
	}

	private func pressReleaseOffsetBinding(_ offset: ReleaseReminderOffset) -> Binding<Bool> {
		Binding {
			pressReleaseOffsets.contains(offset)
		} set: { isOn in
			if isOn {
				pressReleaseOffsets.insert(offset)
			} else {
				pressReleaseOffsets.remove(offset)
			}
		}
	}

	private func availabilityOffsetBinding(_ offset: ReleaseReminderOffset) -> Binding<Bool> {
		Binding {
			availabilityOffsets.contains(offset)
		} set: { isOn in
			if isOn {
				availabilityOffsets.insert(offset)
			} else {
				availabilityOffsets.remove(offset)
			}
		}
	}

	private func osLevelBinding(for platform: BetaTimeline.Platform) -> Binding<OSNotificationLevel> {
		Binding {
			osLevels[platform.rawValue] ?? .off
		} set: { newValue in
			osLevels[platform.rawValue] = newValue
		}
	}

	private func sync() {
		Task { await push.syncRegistration() }
	}
}
