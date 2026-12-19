import APNS
import APNSCore
import Crypto
import Foundation
import Logging
import Vapor

enum PushDeliveryOutcome: Sendable {
	case sent
	case invalidToken
	case failed(String)
}

protocol PushSender: Sendable {
	var isConfigured: Bool { get }
	func sendAlert(_ request: EventAlertRequest, to token: String, environment: PushEnvironment) async -> PushDeliveryOutcome
	func sendStartLiveActivity(
		attributes: EventActivityAttributesPayload,
		contentState: EventActivityContentStatePayload,
		alertTitle: String,
		alertBody: String,
		to pushToStartToken: String,
		environment: PushEnvironment
	) async -> PushDeliveryOutcome
	func sendUpdateLiveActivity(
		contentState: EventActivityContentStatePayload,
		alertTitle: String?,
		alertBody: String?,
		staleDate: Date?,
		to activityToken: String,
		environment: PushEnvironment
	) async -> PushDeliveryOutcome
	func sendEndLiveActivity(
		contentState: EventActivityContentStatePayload,
		dismissalDate: Date?,
		to activityToken: String,
		environment: PushEnvironment
	) async -> PushDeliveryOutcome
	func shutdown() async
}

/// Real APNs sender backed by APNSwift, supporting both sandbox (development) and production simultaneously.
final class LiveAPNSSender: PushSender {
	private let clients: APNSClients?
	private let hasProduction: Bool
	private let hasSandbox: Bool
	private let bundleID: String
	private let logger: Logger

	var isConfigured: Bool { hasProduction || hasSandbox }

	init(config: ServerConfig.APNS?, logger: Logger) throws {
		self.logger = logger
		bundleID = config?.bundleID ?? "omeriadon.Pomology"

		guard let config, config.isConfigured else {
			clients = nil
			hasProduction = false
			hasSandbox = false
			return
		}

		let clients = APNSClients()
		if let prod = config.production {
			let key = try P256.Signing.PrivateKey(pemRepresentation: prod.privateKeyPEM)
			let auth = APNSClientConfiguration.AuthenticationMethod.jwt(
				privateKey: key,
				keyIdentifier: prod.keyID,
				teamIdentifier: config.teamID
			)
			clients.use(
				APNSClientConfiguration(authenticationMethod: auth, environment: .production),
				as: .production,
				isDefault: true
			)
			hasProduction = true
		} else {
			hasProduction = false
		}

		if let sandbox = config.sandbox {
			let key = try P256.Signing.PrivateKey(pemRepresentation: sandbox.privateKeyPEM)
			let auth = APNSClientConfiguration.AuthenticationMethod.jwt(
				privateKey: key,
				keyIdentifier: sandbox.keyID,
				teamIdentifier: config.teamID
			)
			clients.use(
				APNSClientConfiguration(authenticationMethod: auth, environment: .development),
				as: .development
			)
			hasSandbox = true
		} else {
			hasSandbox = false
		}

		self.clients = clients
	}

	func sendAlert(_ request: EventAlertRequest, to token: String, environment: PushEnvironment) async -> PushDeliveryOutcome {
		guard let client = client(for: environment) else {
			return .failed("APNs is not configured.")
		}
		let alert = APNSAlertNotificationContent(
			title: .raw(request.title),
			subtitle: request.subtitle.map { .raw($0) },
			body: .raw(request.body)
		)
		let notification = APNSAlertNotification(
			alert: alert,
			expiration: .timeIntervalSince1970InSeconds(Int(Date().addingTimeInterval(3600).timeIntervalSince1970)),
			priority: .immediately,
			topic: bundleID,
			payload: EventAlertCustomPayload(eventId: request.eventId, topic: request.topic),
			sound: .default,
			threadID: request.eventId,
			interruptionLevel: request.topic == "event.live" ? .timeSensitive : .active
		)
		return await deliver {
			try await client.sendAlertNotification(notification, deviceToken: token)
		}
	}

	func sendStartLiveActivity(
		attributes: EventActivityAttributesPayload,
		contentState: EventActivityContentStatePayload,
		alertTitle: String,
		alertBody: String,
		to pushToStartToken: String,
		environment: PushEnvironment
	) async -> PushDeliveryOutcome {
		guard let client = client(for: environment) else {
			return .failed("APNs is not configured.")
		}
		let notification = APNSStartLiveActivityNotification(
			expiration: .timeIntervalSince1970InSeconds(Int(Date().addingTimeInterval(1800).timeIntervalSince1970)),
			priority: .immediately,
			appID: bundleID,
			contentState: contentState,
			timestamp: Int(Date().timeIntervalSince1970),
			attributes: attributes,
			attributesType: "EventActivityAttributes",
			alert: APNSAlertNotificationContent(title: .raw(alertTitle), body: .raw(alertBody)),
			relevanceScore: 100
		)
		return await deliver {
			try await client.sendStartLiveActivityNotification(notification, pushToStartToken: pushToStartToken)
		}
	}

	func sendUpdateLiveActivity(
		contentState: EventActivityContentStatePayload,
		alertTitle: String?,
		alertBody: String?,
		staleDate: Date?,
		to activityToken: String,
		environment: PushEnvironment
	) async -> PushDeliveryOutcome {
		guard let client = client(for: environment) else {
			return .failed("APNs is not configured.")
		}
		let alert: APNSAlertNotificationContent? = if alertTitle != nil || alertBody != nil {
			APNSAlertNotificationContent(
				title: alertTitle.map { .raw($0) },
				body: alertBody.map { .raw($0) }
			)
		} else {
			nil
		}
		let notification = APNSLiveActivityNotification(
			expiration: .timeIntervalSince1970InSeconds(Int(Date().addingTimeInterval(1800).timeIntervalSince1970)),
			priority: .immediately,
			appID: bundleID,
			contentState: contentState,
			event: .update,
			alert: alert,
			timestamp: Int(Date().timeIntervalSince1970),
			staleDate: staleDate.map { Int($0.timeIntervalSince1970) },
			relevanceScore: 100
		)
		return await deliver {
			try await client.sendLiveActivityNotification(notification, deviceToken: activityToken)
		}
	}

	func sendEndLiveActivity(
		contentState: EventActivityContentStatePayload,
		dismissalDate: Date?,
		to activityToken: String,
		environment: PushEnvironment
	) async -> PushDeliveryOutcome {
		guard let client = client(for: environment) else {
			return .failed("APNs is not configured.")
		}
		let dismissal: APNSLiveActivityDismissalDate = if let dismissalDate {
			.date(dismissalDate)
		} else {
			.immediately
		}
		let notification = APNSLiveActivityNotification(
			expiration: .timeIntervalSince1970InSeconds(Int(Date().addingTimeInterval(1800).timeIntervalSince1970)),
			priority: .immediately,
			appID: bundleID,
			contentState: contentState,
			event: .end,
			timestamp: Int(Date().timeIntervalSince1970),
			dismissalDate: dismissal
		)
		return await deliver {
			try await client.sendLiveActivityNotification(notification, deviceToken: activityToken)
		}
	}

	func shutdown() async {
		try? await clients?.shutdown()
	}

	private func client(for environment: PushEnvironment) -> APNSClients.Client? {
		guard let clients else { return nil }
		return switch environment {
			case .development: hasSandbox ? clients.client(.development) : nil
			case .production: hasProduction ? clients.client(.production) : nil
		}
	}

	private func deliver(_ send: () async throws -> APNSResponse) async -> PushDeliveryOutcome {
		do {
			_ = try await send()
			return .sent
		} catch let error as APNSError {
			if let reason = error.reason {
				switch reason {
					case .badDeviceToken, .unregistered, .deviceTokenNotForTopic:
						return .invalidToken
					default:
						logger.warning("APNs rejected push: \(reason)")
						return .failed(String(describing: reason))
				}
			}
			logger.warning("APNs error (HTTP \(error.responseStatus)): \(error)")
			return .failed("HTTP \(error.responseStatus)")
		} catch {
			logger.warning("APNs transport error: \(error)")
			return .failed(error.localizedDescription)
		}
	}
}
