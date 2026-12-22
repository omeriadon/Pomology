@testable import App
import Foundation
import Testing
import VaporTesting

private actor MockPushSender: PushSender {
	let isConfigured: Bool
	var invalidTokens: Set<String> = []
	var alertsSent: [(eventId: String, token: String, env: PushEnvironment)] = []
	var startsSent: [(eventId: String, token: String, env: PushEnvironment)] = []
	var updatesSent: [(status: String, token: String, env: PushEnvironment)] = []
	var endsSent: [(status: String, token: String, env: PushEnvironment)] = []

	init(isConfigured: Bool = true, invalidTokens: Set<String> = []) {
		self.isConfigured = isConfigured
		self.invalidTokens = invalidTokens
	}

	func sendAlert(_ request: EventAlertRequest, to token: String, environment: PushEnvironment) async -> PushDeliveryOutcome {
		if invalidTokens.contains(token) { return .invalidToken }
		alertsSent.append((request.eventId, token, environment))
		return .sent
	}

	func sendStartLiveActivity(
		attributes: EventActivityAttributesPayload,
		contentState _: EventActivityContentStatePayload,
		alertTitle _: String,
		alertBody _: String,
		to pushToStartToken: String,
		environment: PushEnvironment
	) async -> PushDeliveryOutcome {
		if invalidTokens.contains(pushToStartToken) { return .invalidToken }
		startsSent.append((attributes.eventID, pushToStartToken, environment))
		return .sent
	}

	func sendUpdateLiveActivity(
		contentState: EventActivityContentStatePayload,
		alertTitle _: String?,
		alertBody _: String?,
		staleDate _: Date?,
		to activityToken: String,
		environment: PushEnvironment
	) async -> PushDeliveryOutcome {
		if invalidTokens.contains(activityToken) { return .invalidToken }
		updatesSent.append((contentState.status, activityToken, environment))
		return .sent
	}

	func sendEndLiveActivity(
		contentState: EventActivityContentStatePayload,
		dismissalDate _: Date?,
		to activityToken: String,
		environment: PushEnvironment
	) async -> PushDeliveryOutcome {
		if invalidTokens.contains(activityToken) { return .invalidToken }
		endsSent.append((contentState.status, activityToken, environment))
		return .sent
	}

	func shutdown() async {}
}

@Suite("Pomology Push Server")
struct AppTests {
	private func withTestApp(
		adminToken: String? = "test-secret",
		sender: MockPushSender = MockPushSender(),
		_ body: (any TestingApplicationTester, MockPushSender) async throws -> Void
	) async throws {
		let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("pomology-server-tests-\(UUID().uuidString)")
		defer { try? FileManager.default.removeItem(at: tempDir) }

		let config = ServerConfig(
			adminToken: adminToken,
			dataDirectory: tempDir.path,
			hostname: "127.0.0.1",
			port: 0,
			apns: nil
		)
		try await withApp(configure: { app in
			try await configure(app, config: config, pushSender: sender)
		}) { app in
			try await body(app, sender)
		}
	}

	@Test("Health endpoint returns ok and counts")
	func healthCheck() async throws {
		try await withTestApp { app, _ in
			try await app.test(.GET, "health") { res async throws in
				#expect(res.status == .ok)
				let health = try res.content.decode(HealthResponse.self)
				#expect(health.status == "ok")
				#expect(health.apnsConfigured)
				#expect(health.devices == 0)
				#expect(health.liveActivities == 0)
			}
		}
	}

	@Test("Privacy policy is served as a web page")
	func privacyPolicy() async throws {
		try await withTestApp { app, _ in
			try await app.test(.GET, "privacy") { res async in
				#expect(res.status == .ok)
				#expect(res.headers.contentType == .html)
				#expect(res.body.string.contains("Pomology Privacy Policy"))
			}
		}
		#expect(PrivacyPolicy.html(contactEmail: "a@example.com").contains("mailto:a@example.com"))
	}

	@Test("APNs settings accept a wrapped key and say what's missing")
	func apnsSettings() {
		let pem = "-----BEGIN PRIVATE KEY-----\n\(String(repeating: "A", count: 120))\n-----END PRIVATE KEY-----"
		let wrapped = Data(pem.utf8).base64EncodedString(options: [.lineLength64Characters, .endLineWithLineFeed])
		var values = ["APNS_TEAM_ID": "TEAM", "APNS_KEY_ID": "KEY", "APNS_PRIVATE_KEY_BASE64": wrapped]

		let complete = ServerConfig.fromEnvironment { values[$0] }
		#expect(complete.apns?.production?.privateKeyPEM == pem)
		#expect(complete.apnsProblems.isEmpty)

		values["APNS_TEAM_ID"] = nil
		let incomplete = ServerConfig.fromEnvironment { values[$0] }
		#expect(incomplete.apns == nil)
		#expect(incomplete.apnsProblems == ["APNS_TEAM_ID is missing"])
	}

	@Test("Admin routes require bearer token")
	func adminAuth() async throws {
		try await withTestApp(adminToken: "secret-123") { app, _ in
			try await app.test(.GET, "v1/admin/stats") { res async in
				#expect(res.status == .unauthorized)
			}

			try await app.test(.GET, "v1/admin/stats", beforeRequest: { req in
				req.headers.bearerAuthorization = .init(token: "secret-123")
			}) { res async throws in
				#expect(res.status == .ok)
				let stats = try res.content.decode(StatsResponse.self)
				#expect(stats.totalDevices == 0)
			}
		}
	}

	@Test("Device registration, event alert broadcast, and stale token pruning")
	func alertBroadcastAndPruning() async throws {
		let sender = MockPushSender(invalidTokens: ["bad-token"])
		try await withTestApp(sender: sender) { app, sender in
			// Register two devices: one valid, one invalid token.
			try await app.test(.POST, "v1/devices/register", beforeRequest: { req in
				try req.content.encode(DeviceRegistrationRequest(
					deviceId: "dev-1",
					accountId: "acct-1",
					platform: .ios,
					environment: .development,
					deviceToken: "good-token",
					liveActivityStartToken: "start-token-1",
					liveActivitiesEnabled: true,
					topics: ["event.confirmed", "event.live"]
				))
			}) { res async in
				#expect(res.status == .noContent)
			}

			try await app.test(.POST, "v1/devices/register", beforeRequest: { req in
				try req.content.encode(DeviceRegistrationRequest(
					deviceId: "dev-2",
					accountId: "acct-2",
					platform: .macos,
					environment: .production,
					deviceToken: "bad-token",
					liveActivityStartToken: nil,
					liveActivitiesEnabled: false,
					topics: ["event.confirmed"]
				))
			}) { res async in
				#expect(res.status == .noContent)
			}

			try await app.test(.POST, "v1/admin/events/notify", beforeRequest: { req in
				req.headers.bearerAuthorization = .init(token: "test-secret")
				try req.content.encode(EventAlertRequest(
					eventId: "confirmed-2027-09-10",
					topic: "event.confirmed",
					title: "Apple Event Confirmed",
					subtitle: "Glowtime",
					body: "10 September at 3:00 am AEST",
					environment: nil
				))
			}) { res async throws in
				#expect(res.status == .ok)
				let result = try res.content.decode(BroadcastResult.self)
				#expect(result.targeted == 2)
				#expect(result.sent == 1)
				#expect(result.pruned == 1)
				#expect(result.failed == 0)
			}

			let sent = await sender.alertsSent
			#expect(sent.count == 1)
			#expect(sent.first?.token == "good-token")
		}
	}

	@Test("Live Activity start, update, and end lifecycle")
	func liveActivityLifecycle() async throws {
		try await withTestApp { app, sender in
			try await app.test(.POST, "v1/devices/register", beforeRequest: { req in
				try req.content.encode(DeviceRegistrationRequest(
					deviceId: "iphone-1",
					accountId: "acct-live",
					platform: .ios,
					environment: .development,
					deviceToken: "dev-token",
					liveActivityStartToken: "pts-token-1",
					liveActivitiesEnabled: true,
					topics: ["event.live"]
				))
			}) { res async in
				#expect(res.status == .noContent)
			}

			// Push-to-start
			try await app.test(.POST, "v1/admin/live-activities/start", beforeRequest: { req in
				req.headers.bearerAuthorization = .init(token: "test-secret")
				try req.content.encode(StartLiveActivityRequest(
					eventId: "confirmed-2027-09-10",
					title: "September Event",
					eventName: "Glowtime",
					format: "keynote",
					startsAt: "2027-09-09T17:00:00Z",
					watchURL: "https://tv.apple.com/",
					alertTitle: "Apple Event is Live",
					alertBody: "Follow along live in Pomology.",
					contentState: LiveActivityContentStateInput(
						phase: .live,
						status: "Keynote starting",
						headline: nil,
						announcementCount: 0,
						endsAt: "2027-09-09T19:00:00Z"
					),
					environment: nil
				))
			}) { res async throws in
				#expect(res.status == .ok)
				let result = try res.content.decode(BroadcastResult.self)
				#expect(result.sent == 1)
			}

			// App registers the per-activity update token
			try await app.test(.POST, "v1/activities/register", beforeRequest: { req in
				try req.content.encode(ActivityRegistrationRequest(
					deviceId: "iphone-1",
					eventId: "confirmed-2027-09-10",
					activityPushToken: "act-token-1",
					environment: .development
				))
			}) { res async in
				#expect(res.status == .noContent)
			}

			// Update Live Activity
			try await app.test(.POST, "v1/admin/live-activities/update", beforeRequest: { req in
				req.headers.bearerAuthorization = .init(token: "test-secret")
				try req.content.encode(UpdateLiveActivityRequest(
					eventId: "confirmed-2027-09-10",
					contentState: LiveActivityContentStateInput(
						phase: .live,
						status: "iPhone 19 Pro",
						headline: "A21 Pro chip introduced",
						announcementCount: 1,
						endsAt: nil
					),
					alertTitle: nil,
					alertBody: nil,
					staleDate: nil,
					environment: nil
				))
			}) { res async throws in
				#expect(res.status == .ok)
				let result = try res.content.decode(BroadcastResult.self)
				#expect(result.sent == 1)
			}

			// End Live Activity
			try await app.test(.POST, "v1/admin/live-activities/end", beforeRequest: { req in
				req.headers.bearerAuthorization = .init(token: "test-secret")
				try req.content.encode(EndLiveActivityRequest(
					eventId: "confirmed-2027-09-10",
					contentState: LiveActivityContentStateInput(
						phase: .ended,
						status: "Event concluded",
						headline: "4 products announced",
						announcementCount: 4,
						endsAt: nil
					),
					dismissalDate: nil,
					environment: nil
				))
			}) { res async throws in
				#expect(res.status == .ok)
				let result = try res.content.decode(BroadcastResult.self)
				#expect(result.sent == 1)
			}

			#expect(await sender.startsSent.count == 1)
			#expect(await sender.updatesSent.count == 1)
			#expect(await sender.endsSent.count == 1)
		}
	}

	@Test("Updating preferences on one device propagates to all devices sharing the same accountId")
	func accountWidePreferences() async throws {
		try await withTestApp { app, _ in
			// Register iPhone and Mac under the same iCloud accountId.
			try await app.test(.POST, "v1/devices/register", beforeRequest: { req in
				try req.content.encode(DeviceRegistrationRequest(
					deviceId: "iphone-a",
					accountId: "icloud-acct-1",
					platform: .ios,
					environment: .development,
					deviceToken: "iphone-token",
					liveActivityStartToken: "iphone-pts",
					liveActivitiesEnabled: true,
					topics: ["event.confirmed", "event.live"]
				))
			}) { res async in
				#expect(res.status == .noContent)
			}

			try await app.test(.POST, "v1/devices/register", beforeRequest: { req in
				try req.content.encode(DeviceRegistrationRequest(
					deviceId: "mac-a",
					accountId: "icloud-acct-1",
					platform: .macos,
					environment: .development,
					deviceToken: "mac-token",
					liveActivityStartToken: nil,
					liveActivitiesEnabled: true,
					topics: ["event.confirmed", "event.live"]
				))
			}) { res async in
				#expect(res.status == .noContent)
			}

			// Disable all topics and Live Activities from the Mac.
			try await app.test(.POST, "v1/devices/register", beforeRequest: { req in
				try req.content.encode(DeviceRegistrationRequest(
					deviceId: "mac-a",
					accountId: "icloud-acct-1",
					platform: .macos,
					environment: .development,
					deviceToken: "mac-token",
					liveActivityStartToken: nil,
					liveActivitiesEnabled: false,
					topics: []
				))
			}) { res async in
				#expect(res.status == .noContent)
			}

			// Neither iPhone nor Mac should receive alerts or Live Activity starts now.
			try await app.test(.POST, "v1/admin/events/notify", beforeRequest: { req in
				req.headers.bearerAuthorization = .init(token: "test-secret")
				try req.content.encode(EventAlertRequest(
					eventId: "confirmed-2027-09-10",
					topic: "event.confirmed",
					title: "Confirmed",
					subtitle: nil,
					body: "Details",
					environment: nil
				))
			}) { res async throws in
				let result = try res.content.decode(BroadcastResult.self)
				#expect(result.targeted == 0)
			}

			try await app.test(.POST, "v1/admin/live-activities/start", beforeRequest: { req in
				req.headers.bearerAuthorization = .init(token: "test-secret")
				try req.content.encode(StartLiveActivityRequest(
					eventId: "confirmed-2027-09-10",
					title: "September Event",
					eventName: nil,
					format: "keynote",
					startsAt: "2027-09-09T17:00:00Z",
					watchURL: nil,
					alertTitle: "Live",
					alertBody: "Starting",
					contentState: LiveActivityContentStateInput(
						phase: .live,
						status: "Live",
						headline: nil,
						announcementCount: 0,
						endsAt: nil
					),
					environment: nil
				))
			}) { res async throws in
				let result = try res.content.decode(BroadcastResult.self)
				#expect(result.targeted == 0)
			}
		}
	}
}
