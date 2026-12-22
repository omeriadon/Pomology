import Defaults
import Foundation
import OSLog
import UserNotifications
#if os(iOS)
	import ActivityKit
	import UIKit
#elseif os(macOS)
	import AppKit
#endif

/// Manages APNs device registration, event notification preferences, and iOS Live Activity tokens.
@Observable
@MainActor
final class PushManager {
	static let shared = PushManager()

	enum RegistrationState: Equatable {
		case idle
		case unregistered
		case registered
		case serverNotConfigured
		case failed(String)

		var description: String {
			switch self {
				case .idle: "Checking…"
				case .unregistered: "Not registered"
				case .registered: "Registered for event notifications"
				case .serverNotConfigured: "Push server URL not configured"
				case let .failed(reason): "Registration failed: \(reason)"
			}
		}
	}

	private let logger = Logger(subsystem: "omeriadon.Pomology", category: "Push")

	private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined
	private(set) var registrationState: RegistrationState = .idle
	private(set) var deviceTokenHex: String?
	private(set) var liveActivityStartTokenHex: String?
	private(set) var activeEventIDs: Set<String> = []

	private var started = false
	#if os(iOS)
		private var activityObserverTask: Task<Void, Never>?
		private var pushToStartObserverTask: Task<Void, Never>?
		private var perActivityTokenTasks: [String: Task<Void, Never>] = [:]
	#endif

	private init() {}

	var serverBaseURL: URL? {
		let raw = PushConfig.defaultServerURL.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !raw.isEmpty, let url = URL(string: raw), url.scheme == "https" || url.scheme == "http" else {
			return nil
		}
		return url
	}

	var deviceID: String {
		let existing = Defaults[.pushDeviceID]
		if !existing.isEmpty { return existing }
		let generated = UUID().uuidString.lowercased()
		Defaults[.pushDeviceID] = generated
		return generated
	}

	var accountID: String {
		let existing = Defaults[.pushAccountID]
		if !existing.isEmpty { return existing }
		let generated = UUID().uuidString.lowercased()
		Defaults[.pushAccountID] = generated
		return generated
	}

	var selectedTopics: [String] {
		var topics: [String] = []

		if Defaults[.notifyLeadershipChanges] {
			topics.append("leadership.changes")
		}

		let eventOffsets = Defaults[.notifyEventReminderOffsets]
		if !eventOffsets.isEmpty {
			topics.append("event.confirmed")
			topics.append("event.reminder")
			for offset in EventReminderOffset.allCases where eventOffsets.contains(offset) {
				topics.append("event.reminder.\(offset.rawValue)")
			}
			if eventOffsets.contains(.atStart) {
				topics.append("event.live")
			}
		}

		let pressOffsets = Defaults[.notifyPressReleaseOffsets]
		if !pressOffsets.isEmpty {
			topics.append("pressRelease.confirmed")
			for offset in ReleaseReminderOffset.allCases where pressOffsets.contains(offset) {
				topics.append("pressRelease.\(offset.rawValue)")
			}
		}

		let availabilityOffsets = Defaults[.notifyAvailabilityOffsets]
		for offset in ReleaseReminderOffset.allCases where availabilityOffsets.contains(offset) {
			topics.append("availability.\(offset.rawValue)")
		}

		let osLevels = Defaults[.notifyOSLevels]
		for platform in BetaTimeline.Platform.allCases {
			let level = osLevels[platform.rawValue] ?? .off
			switch level {
				case .off:
					break
				case .publicOnly:
					topics.append("os.\(platform.rawValue).public")
				case .publicBeta:
					topics.append("os.\(platform.rawValue).public")
					topics.append("os.\(platform.rawValue).publicBeta")
				case .developerBeta:
					topics.append("os.\(platform.rawValue).public")
					topics.append("os.\(platform.rawValue).publicBeta")
					topics.append("os.\(platform.rawValue).developerBeta")
			}
		}

		return topics
	}

	/// Called once at app launch to check current notification authorisation and begin observing tokens.
	func start() {
		guard !started else { return }
		started = true
		Task {
			await refreshAuthorizationStatus()
			if authorizationStatus == .authorized || authorizationStatus == .provisional {
				registerForRemoteNotifications()
			}
			#if os(iOS)
				observeLiveActivities()
			#endif
		}
	}

	func refreshAuthorizationStatus() async {
		let settings = await UNUserNotificationCenter.current().notificationSettings()
		authorizationStatus = settings.authorizationStatus
		if authorizationStatus == .denied || authorizationStatus == .notDetermined {
			registrationState = .unregistered
		}
	}

	/// Requests user permission for alerts, badges, and sounds, then registers with APNs.
	func requestAuthorization() async {
		do {
			let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])
			await refreshAuthorizationStatus()
			if granted {
				registerForRemoteNotifications()
			}
		} catch {
			logger.error("Notification authorisation failed: \(error)")
			registrationState = .failed(error.localizedDescription)
		}
	}

	func registerForRemoteNotifications() {
		#if os(iOS)
			UIApplication.shared.registerForRemoteNotifications()
		#elseif os(macOS)
			NSApplication.shared.registerForRemoteNotifications()
		#endif
	}

	func handleDeviceToken(_ tokenData: Data) {
		let hex = tokenData.map { String(format: "%02x", $0) }.joined()
		deviceTokenHex = hex
		logger.info("Received APNs device token (\(hex.prefix(8))…)")
		Task { await syncRegistration() }
	}

	func handleRegistrationFailure(_ error: any Error) {
		logger.error("APNs registration failed: \(error)")
		registrationState = .failed(error.localizedDescription)
	}

	/// Pushes the latest device token, Live Activity push-to-start token, and topic preferences to the Vapor server.
	func syncRegistration() async {
		guard let baseURL = serverBaseURL else {
			registrationState = .serverNotConfigured
			return
		}
		guard deviceTokenHex != nil || liveActivityStartTokenHex != nil else {
			registrationState = .unregistered
			return
		}

		let payload = DeviceRegistrationPayload(
			deviceId: deviceID,
			accountId: accountID,
			platform: PushConfig.Platform.current.rawValue,
			environment: PushConfig.Environment.current.rawValue,
			deviceToken: deviceTokenHex,
			liveActivityStartToken: liveActivityStartTokenHex,
			liveActivitiesEnabled: Defaults[.liveActivitiesEnabled],
			topics: selectedTopics
		)

		do {
			try await postJSON(payload, to: baseURL.appending(path: "v1/devices/register"))
			registrationState = .registered
		} catch {
			logger.error("Failed to sync push registration: \(error)")
			registrationState = .failed(error.localizedDescription)
		}
	}

	// MARK: - Live Activities (iOS)

	#if os(iOS)
		func isFollowingLiveActivity(for eventID: String) -> Bool {
			activeEventIDs.contains(eventID)
		}

		/// Starts a local Live Activity for a confirmed or live event and registers its update push token with the server.
		func startLiveActivity(for event: ConfirmedEvent) async {
			guard ActivityAuthorizationInfo().areActivitiesEnabled else {
				logger.warning("Live Activities are disabled in system settings.")
				return
			}
			// Avoid duplicates for the same event.
			if Activity<EventActivityAttributes>.activities.contains(where: { $0.attributes.eventID == event.id }) {
				refreshActiveEventIDs()
				return
			}

			let phase: EventActivityAttributes.Phase = switch event.phase() {
				case .scheduled: .upcoming
				case .live: .live
				case .ended: .ended
			}
			let attributes = EventActivityAttributes(
				eventID: event.id,
				title: event.title,
				eventName: event.name?.value.string,
				format: event.format,
				startsAt: event.startDate ?? .now,
				watchURL: event.watch?.appleTV ?? event.watch?.youtube
			)
			let state = EventActivityAttributes.ContentState(
				phase: phase,
				status: event.live?.status ?? (phase == .live ? "Live now" : "Confirmed event"),
				headline: event.live?.headline,
				announcementCount: event.live?.announcements?.count ?? 0,
				endsAt: event.endDate
			)
			let content = ActivityContent(state: state, staleDate: event.endDate)
			do {
				let activity = try Activity.request(attributes: attributes, content: content, pushType: .token)
				refreshActiveEventIDs()
				observePushTokens(for: activity)
			} catch {
				logger.error("Couldn't start Live Activity for \(event.id): \(error)")
			}
		}

		func endLiveActivity(for eventID: String) async {
			let matching = Activity<EventActivityAttributes>.activities.filter { $0.attributes.eventID == eventID }
			for activity in matching {
				let finalState = EventActivityAttributes.ContentState(
					phase: .ended,
					status: "Event concluded",
					headline: activity.content.state.headline,
					announcementCount: activity.content.state.announcementCount,
					endsAt: .now
				)
				await activity.end(ActivityContent(state: finalState, staleDate: nil), dismissalPolicy: .immediate)
			}
			refreshActiveEventIDs()
		}

		private func observeLiveActivities() {
			refreshActiveEventIDs()
			for activity in Activity<EventActivityAttributes>.activities {
				observePushTokens(for: activity)
			}

			pushToStartObserverTask?.cancel()
			pushToStartObserverTask = Task { [weak self] in
				for await tokenData in Activity<EventActivityAttributes>.pushToStartTokenUpdates {
					guard let self else { return }
					let hex = tokenData.map { String(format: "%02x", $0) }.joined()
					liveActivityStartTokenHex = hex
					logger.info("Received Live Activity push-to-start token (\(hex.prefix(8))…)")
					await syncRegistration()
				}
			}

			activityObserverTask?.cancel()
			activityObserverTask = Task { [weak self] in
				for await activity in Activity<EventActivityAttributes>.activityUpdates {
					guard let self else { return }
					refreshActiveEventIDs()
					observePushTokens(for: activity)
				}
			}
		}

		private func observePushTokens(for activity: Activity<EventActivityAttributes>) {
			let activityID = activity.id
			let eventID = activity.attributes.eventID
			perActivityTokenTasks[activityID]?.cancel()
			perActivityTokenTasks[activityID] = Task { [weak self] in
				for await tokenData in activity.pushTokenUpdates {
					guard let self else { return }
					let hex = tokenData.map { String(format: "%02x", $0) }.joined()
					logger.info("Received Live Activity update token for \(eventID) (\(hex.prefix(8))…)")
					await registerActivityPushToken(hex, eventID: eventID)
				}
			}
		}

		private func refreshActiveEventIDs() {
			activeEventIDs = Set(Activity<EventActivityAttributes>.activities.map(\.attributes.eventID))
		}

		private func registerActivityPushToken(_ tokenHex: String, eventID: String) async {
			guard let baseURL = serverBaseURL else { return }
			let payload = ActivityRegistrationPayload(
				deviceId: deviceID,
				eventId: eventID,
				activityPushToken: tokenHex,
				environment: PushConfig.Environment.current.rawValue
			)
			do {
				try await postJSON(payload, to: baseURL.appending(path: "v1/activities/register"))
			} catch {
				logger.error("Failed to register Live Activity token for \(eventID): \(error)")
			}
		}
	#endif

	// MARK: - Networking

	private func postJSON(_ body: some Encodable, to url: URL) async throws {
		var request = URLRequest(url: url)
		request.httpMethod = "POST"
		request.setValue("application/json", forHTTPHeaderField: "Content-Type")
		request.httpBody = try JSONEncoder().encode(body)
		let (_, response) = try await URLSession.shared.data(for: request)
		guard let http = response as? HTTPURLResponse, (200 ..< 300).contains(http.statusCode) else {
			let code = (response as? HTTPURLResponse)?.statusCode ?? -1
			throw URLError(.badServerResponse, userInfo: [NSLocalizedDescriptionKey: "HTTP \(code)"])
		}
	}
}

private nonisolated struct DeviceRegistrationPayload: Encodable, Sendable {
	let deviceId: String
	let accountId: String
	let platform: String
	let environment: String
	let deviceToken: String?
	let liveActivityStartToken: String?
	let liveActivitiesEnabled: Bool
	let topics: [String]
}

private nonisolated struct ActivityRegistrationPayload: Encodable, Sendable {
	let deviceId: String
	let eventId: String
	let activityPushToken: String
	let environment: String
}

// MARK: - App Delegate Bridge

#if os(iOS)
	final class AppNotificationDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
		func application(_: UIApplication, didFinishLaunchingWithOptions _: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
			UNUserNotificationCenter.current().delegate = self
			return true
		}

		func application(_: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
			Task { @MainActor in
				PushManager.shared.handleDeviceToken(deviceToken)
			}
		}

		func application(_: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: any Error) {
			Task { @MainActor in
				PushManager.shared.handleRegistrationFailure(error)
			}
		}

		nonisolated func userNotificationCenter(
			_: UNUserNotificationCenter,
			willPresent _: UNNotification
		) async -> UNNotificationPresentationOptions {
			[.banner, .list, .sound]
		}

		nonisolated func userNotificationCenter(
			_: UNUserNotificationCenter,
			didReceive response: UNNotificationResponse
		) async {
			let userInfo = response.notification.request.content.userInfo
			let eventID = userInfo["eventId"] as? String
			await MainActor.run {
				if let eventID {
					AppBridge.browser?.open(DeepLink.event(eventID), in: Catalogue.bundled)
				} else {
					AppBridge.browser?.open(DeepLink.events, in: Catalogue.bundled)
				}
			}
		}
	}
#elseif os(macOS)
	final class AppNotificationDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
		func applicationDidFinishLaunching(_: Notification) {
			UNUserNotificationCenter.current().delegate = self
		}

		func application(_: NSApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
			Task { @MainActor in
				PushManager.shared.handleDeviceToken(deviceToken)
			}
		}

		func application(_: NSApplication, didFailToRegisterForRemoteNotificationsWithError error: any Error) {
			Task { @MainActor in
				PushManager.shared.handleRegistrationFailure(error)
			}
		}

		nonisolated func userNotificationCenter(
			_: UNUserNotificationCenter,
			willPresent _: UNNotification
		) async -> UNNotificationPresentationOptions {
			[.banner, .list, .sound]
		}

		nonisolated func userNotificationCenter(
			_: UNUserNotificationCenter,
			didReceive response: UNNotificationResponse
		) async {
			let userInfo = response.notification.request.content.userInfo
			let eventID = userInfo["eventId"] as? String
			await MainActor.run {
				if let eventID {
					AppBridge.browser?.open(DeepLink.event(eventID), in: Catalogue.bundled)
				} else {
					AppBridge.browser?.open(DeepLink.events, in: Catalogue.bundled)
				}
			}
		}
	}
#endif
