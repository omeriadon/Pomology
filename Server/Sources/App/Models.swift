import Foundation
import Vapor

enum PushEnvironment: String, Codable, Sendable, CaseIterable {
	case development
	case production
}

enum DevicePlatform: String, Codable, Sendable, CaseIterable {
	case ios
	case macos
}

// MARK: - Stored Records

struct DeviceRecord: Codable, Sendable, Equatable {
	let deviceId: String
	var accountId: String?
	var platform: DevicePlatform
	var environment: PushEnvironment
	var deviceToken: String?
	var liveActivityStartToken: String?
	var liveActivitiesEnabled: Bool
	var topics: [String]
	var updatedAt: Date
}

struct ActivityTokenRecord: Codable, Sendable, Equatable {
	let deviceId: String
	let eventId: String
	var activityPushToken: String
	var environment: PushEnvironment
	var updatedAt: Date
}

// MARK: - Client Registration DTOs

struct DeviceRegistrationRequest: Content, Sendable {
	let deviceId: String
	let accountId: String?
	let platform: DevicePlatform
	let environment: PushEnvironment
	let deviceToken: String?
	let liveActivityStartToken: String?
	let liveActivitiesEnabled: Bool?
	let topics: [String]
}

struct ActivityRegistrationRequest: Content, Sendable {
	let deviceId: String
	let eventId: String
	let activityPushToken: String
	let environment: PushEnvironment
}

// MARK: - Live Activity Payloads (matching Pomology/Model/EventActivityAttributes.swift)

enum LiveActivityPhase: String, Codable, Sendable {
	case upcoming
	case live
	case ended
}

struct LiveActivityContentStateInput: Content, Sendable {
	let phase: LiveActivityPhase
	let status: String
	let headline: String?
	let announcementCount: Int
	/// ISO 8601 timestamp, optional.
	let endsAt: String?

	func toAPNSState() throws -> EventActivityContentStatePayload {
		let parsedEnd: Date? = try endsAt.map { value in
			guard let date = parseISO8601(value) else {
				throw Abort(.badRequest, reason: "Invalid ISO 8601 date for endsAt: \(value)")
			}
			return date
		}
		return EventActivityContentStatePayload(
			phase: phase,
			status: status,
			headline: headline,
			announcementCount: announcementCount,
			endsAt: parsedEnd
		)
	}
}

/// Encoded directly into APNs `aps.content-state` using default JSONEncoder (matching ActivityKit's JSONDecoder).
struct EventActivityContentStatePayload: Encodable, Sendable {
	let phase: LiveActivityPhase
	let status: String
	let headline: String?
	let announcementCount: Int
	let endsAt: Date?
}

/// Encoded directly into APNs `aps.attributes` for push-to-start Live Activities.
struct EventActivityAttributesPayload: Encodable, Sendable {
	let eventID: String
	let title: String
	let eventName: String?
	let format: String
	let startsAt: Date
	let watchURL: URL?
}

// MARK: - Admin Broadcast DTOs

struct EventAlertRequest: Content, Sendable {
	let eventId: String
	/// One of `event.confirmed`, `event.reminder`, `event.live`.
	let topic: String
	let title: String
	let subtitle: String?
	let body: String
	/// Optional filter to target only `development` or `production` devices.
	let environment: PushEnvironment?
}

struct StartLiveActivityRequest: Content, Sendable {
	let eventId: String
	let title: String
	let eventName: String?
	/// `"keynote"` or `"release"`.
	let format: String
	/// ISO 8601 timestamp when the event starts.
	let startsAt: String
	let watchURL: String?
	let alertTitle: String
	let alertBody: String
	let contentState: LiveActivityContentStateInput
	let environment: PushEnvironment?
}

struct UpdateLiveActivityRequest: Content, Sendable {
	let eventId: String
	let contentState: LiveActivityContentStateInput
	let alertTitle: String?
	let alertBody: String?
	/// Optional ISO 8601 timestamp when the Live Activity becomes stale.
	let staleDate: String?
	let environment: PushEnvironment?
}

struct EndLiveActivityRequest: Content, Sendable {
	let eventId: String
	let contentState: LiveActivityContentStateInput
	/// Optional ISO 8601 timestamp when iOS should dismiss the ended Live Activity. Omit for immediate dismissal.
	let dismissalDate: String?
	let environment: PushEnvironment?
}

// MARK: - Responses

struct HealthResponse: Content, Sendable {
	let status: String
	let apnsConfigured: Bool
	let devices: Int
	let liveActivities: Int
}

struct StatsResponse: Content, Sendable {
	let apnsConfigured: Bool
	let totalDevices: Int
	let devicesByEnvironment: [String: Int]
	let devicesByPlatform: [String: Int]
	let devicesWithLiveActivityStartToken: Int
	let activeLiveActivitiesByEvent: [String: Int]
}

struct BroadcastResult: Content, Sendable {
	let targeted: Int
	let sent: Int
	let failed: Int
	let pruned: Int
}

struct EventAlertCustomPayload: Encodable, Sendable {
	let eventId: String
	let topic: String
}

func parseISO8601(_ value: String) -> Date? {
	let withFractional = ISO8601DateFormatter()
	withFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
	if let date = withFractional.date(from: value) {
		return date
	}
	let standard = ISO8601DateFormatter()
	standard.formatOptions = [.withInternetDateTime]
	return standard.date(from: value)
}
