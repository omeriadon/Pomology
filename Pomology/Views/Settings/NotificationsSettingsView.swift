import Defaults
import SwiftUI
import UserNotifications

/// Full Notifications settings page, pushed from Settings on iOS and shown as its own tab on macOS.
struct NotificationsSettingsView: View {
	@Default(.notifyLeadershipChanges) private var notifyLeadershipChanges
	@Default(.notifyEventReminderOffsets) private var eventOffsets
	@Default(.notifyPressReleaseOffsets) private var pressReleaseOffsets
	@Default(.notifyAvailabilityOffsets) private var availabilityOffsets
	@Default(.notifyOSPlatforms) private var osPlatforms
	@Default(.notifyOSLevel) private var osLevel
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
		.revealsRows(on: .notifications) { row in
			if case .eventReminder = row { expandsEventReminders = true }
		}
		.onChange(of: notifyLeadershipChanges) { sync() }
		.onChange(of: eventOffsets) { sync() }
		.onChange(of: pressReleaseOffsets) { sync() }
		.onChange(of: availabilityOffsets) { sync() }
		.onChange(of: osPlatforms) { sync() }
		.onChange(of: osLevel) { sync() }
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
						.findable(.eventReminder(offset))
				}
			} label: {
				HStack {
					Text("Event Reminders")
					Spacer(minLength: 8)
					Text(eventRemindersSummary)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
				.findable(.eventReminders)
			}
			#if os(iOS)
				SettingsToggle(String(localized: "Live Activities"), isOn: $liveActivitiesEnabled)
					.findable(.liveActivities)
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
					.findable(.productRelease(offset))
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
					.findable(.availability(offset))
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
				SettingsToggle(platform.rawValue, isOn: osPlatformBinding(platform))
					.findable(.osPlatform(platform))
			}
			Picker("Notify For", selection: $osLevel) {
				ForEach(OSNotificationLevel.allCases) { level in
					Text(level.title).tag(level)
				}
			}
			.disabled(osPlatforms.isEmpty)
			.findable(.osLevel)
		} header: {
			Text("OS Releases & Betas")
		} footer: {
			Text("Choose the platforms to follow, then whether to be notified for public releases only, public betas as well, or developer betas too.")
		}
	}

	private var leadershipSection: some View {
		Section {
			SettingsToggle(String(localized: "Leadership Changes"), isOn: $notifyLeadershipChanges)
				.findable(.leadershipChanges)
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

	private func osPlatformBinding(_ platform: BetaTimeline.Platform) -> Binding<Bool> {
		Binding {
			osPlatforms.contains(platform.rawValue)
		} set: { isOn in
			if isOn {
				osPlatforms.insert(platform.rawValue)
			} else {
				osPlatforms.remove(platform.rawValue)
			}
		}
	}

	private func sync() {
		Task { await push.syncRegistration() }
	}
}
