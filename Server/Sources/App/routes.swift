import Foundation
import Vapor

func routes(_ app: Application, config: ServerConfig, store: DeviceStore, pushSender: any PushSender) throws {
	// MARK: - Public

	app.get("health") { _ async -> HealthResponse in
		let counts = await store.counts()
		return HealthResponse(
			status: "ok",
			apnsConfigured: pushSender.isConfigured,
			devices: counts.devices,
			liveActivities: counts.liveActivities
		)
	}

	app.get("privacy") { _ -> Response in
		Response(
			headers: ["Content-Type": "text/html; charset=utf-8"],
			body: .init(string: PrivacyPolicy.html(contactEmail: config.contactEmail))
		)
	}

	let v1 = app.grouped("v1")

	v1.post("devices", "register") { req async throws -> HTTPStatus in
		let payload = try req.content.decode(DeviceRegistrationRequest.self)
		guard !payload.deviceId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
			throw Abort(.badRequest, reason: "deviceId must not be empty.")
		}
		await store.upsertDevice(payload)
		return .noContent
	}

	v1.delete("devices", ":deviceId") { req async throws -> HTTPStatus in
		guard let deviceId = req.parameters.get("deviceId"), !deviceId.isEmpty else {
			throw Abort(.badRequest, reason: "Missing deviceId.")
		}
		_ = await store.removeDevice(deviceId)
		return .noContent
	}

	v1.post("activities", "register") { req async throws -> HTTPStatus in
		let payload = try req.content.decode(ActivityRegistrationRequest.self)
		guard !payload.deviceId.isEmpty, !payload.eventId.isEmpty, !payload.activityPushToken.isEmpty else {
			throw Abort(.badRequest, reason: "deviceId, eventId, and activityPushToken are required.")
		}
		await store.upsertActivityToken(payload)
		return .noContent
	}

	// MARK: - Admin (Bearer Token)

	let admin = v1.grouped("admin").grouped(BearerAuthMiddleware(expectedToken: config.adminToken))

	admin.get("stats") { _ async -> StatsResponse in
		await store.stats(apnsConfigured: pushSender.isConfigured)
	}

	admin.post("events", "notify") { req async throws -> BroadcastResult in
		let payload = try req.content.decode(EventAlertRequest.self)
		guard pushSender.isConfigured else {
			throw Abort(.serviceUnavailable, reason: "APNs credentials are not configured on this server.")
		}
		let targets = await store.alertTargets(topic: payload.topic, environment: payload.environment)
		var sent = 0
		var failed = 0
		var pruned = 0
		for target in targets {
			switch await pushSender.sendAlert(payload, to: target.token, environment: target.environment) {
				case .sent:
					sent += 1
				case .invalidToken:
					pruned += 1
					await store.clearDeviceToken(target.token)
				case .failed:
					failed += 1
			}
		}
		return BroadcastResult(targeted: targets.count, sent: sent, failed: failed, pruned: pruned)
	}

	admin.post("live-activities", "start") { req async throws -> BroadcastResult in
		let payload = try req.content.decode(StartLiveActivityRequest.self)
		guard pushSender.isConfigured else {
			throw Abort(.serviceUnavailable, reason: "APNs credentials are not configured on this server.")
		}
		guard let startsAt = parseISO8601(payload.startsAt) else {
			throw Abort(.badRequest, reason: "Invalid ISO 8601 date for startsAt.")
		}
		let contentState = try payload.contentState.toAPNSState()
		let attributes = EventActivityAttributesPayload(
			eventID: payload.eventId,
			title: payload.title,
			eventName: payload.eventName,
			format: payload.format,
			startsAt: startsAt,
			watchURL: payload.watchURL.flatMap(URL.init(string:))
		)

		let targets = await store.liveActivityStartTargets(environment: payload.environment)
		var sent = 0
		var failed = 0
		var pruned = 0
		for target in targets {
			switch await pushSender.sendStartLiveActivity(
				attributes: attributes,
				contentState: contentState,
				alertTitle: payload.alertTitle,
				alertBody: payload.alertBody,
				to: target.token,
				environment: target.environment
			) {
				case .sent:
					sent += 1
				case .invalidToken:
					pruned += 1
					await store.clearLiveActivityStartToken(target.token)
				case .failed:
					failed += 1
			}
		}
		return BroadcastResult(targeted: targets.count, sent: sent, failed: failed, pruned: pruned)
	}

	admin.post("live-activities", "update") { req async throws -> BroadcastResult in
		let payload = try req.content.decode(UpdateLiveActivityRequest.self)
		guard pushSender.isConfigured else {
			throw Abort(.serviceUnavailable, reason: "APNs credentials are not configured on this server.")
		}
		let contentState = try payload.contentState.toAPNSState()
		let staleDate: Date? = try payload.staleDate.map { value in
			guard let parsed = parseISO8601(value) else {
				throw Abort(.badRequest, reason: "Invalid ISO 8601 date for staleDate.")
			}
			return parsed
		}

		let targets = await store.liveActivityUpdateTargets(eventId: payload.eventId, environment: payload.environment)
		var sent = 0
		var failed = 0
		var pruned = 0
		for target in targets {
			switch await pushSender.sendUpdateLiveActivity(
				contentState: contentState,
				alertTitle: payload.alertTitle,
				alertBody: payload.alertBody,
				staleDate: staleDate,
				to: target.token,
				environment: target.environment
			) {
				case .sent:
					sent += 1
				case .invalidToken:
					pruned += 1
					await store.clearActivityPushToken(target.token)
				case .failed:
					failed += 1
			}
		}
		return BroadcastResult(targeted: targets.count, sent: sent, failed: failed, pruned: pruned)
	}

	admin.post("live-activities", "end") { req async throws -> BroadcastResult in
		let payload = try req.content.decode(EndLiveActivityRequest.self)
		guard pushSender.isConfigured else {
			throw Abort(.serviceUnavailable, reason: "APNs credentials are not configured on this server.")
		}
		let contentState = try payload.contentState.toAPNSState()
		let dismissalDate: Date? = try payload.dismissalDate.map { value in
			guard let parsed = parseISO8601(value) else {
				throw Abort(.badRequest, reason: "Invalid ISO 8601 date for dismissalDate.")
			}
			return parsed
		}

		let targets = await store.liveActivityUpdateTargets(eventId: payload.eventId, environment: payload.environment)
		var sent = 0
		var failed = 0
		var pruned = 0
		for target in targets {
			switch await pushSender.sendEndLiveActivity(
				contentState: contentState,
				dismissalDate: dismissalDate,
				to: target.token,
				environment: target.environment
			) {
				case .sent:
					sent += 1
				case .invalidToken:
					pruned += 1
					await store.clearActivityPushToken(target.token)
				case .failed:
					failed += 1
			}
		}
		await store.removeActivityTokens(for: payload.eventId)
		return BroadcastResult(targeted: targets.count, sent: sent, failed: failed, pruned: pruned)
	}
}
