import Foundation
import Logging

/// Persists device push tokens and Live Activity update tokens to a JSON file in `dataDirectory`.
actor DeviceStore {
	private struct Snapshot: Codable {
		var devices: [String: DeviceRecord] = [:]
		/// Keyed by `"\(eventId)::\(deviceId)"`.
		var activities: [String: ActivityTokenRecord] = [:]
	}

	private var snapshot = Snapshot()
	private let fileURL: URL?
	private let logger: Logger

	init(dataDirectory: String?, logger: Logger) {
		self.logger = logger
		if let dataDirectory {
			let directoryURL = URL(fileURLWithPath: dataDirectory, isDirectory: true)
			let stateURL = directoryURL.appendingPathComponent("state.json")
			do {
				try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
				if FileManager.default.fileExists(atPath: stateURL.path) {
					let data = try Data(contentsOf: stateURL)
					let decoder = JSONDecoder()
					decoder.dateDecodingStrategy = .iso8601
					let loaded = try decoder.decode(Snapshot.self, from: data)
					snapshot = loaded
					logger.info("Loaded \(loaded.devices.count) devices and \(loaded.activities.count) Live Activity tokens from \(stateURL.path)")
				}
				fileURL = stateURL
			} catch {
				logger.warning("Could not initialise data directory at \(dataDirectory); keeping tokens in memory only: \(error)")
				fileURL = nil
			}
		} else {
			fileURL = nil
		}
	}

	func upsertDevice(_ request: DeviceRegistrationRequest) {
		let existing = snapshot.devices[request.deviceId]
		let topics = Array(Set(request.topics)).sorted()
		let liveActivitiesEnabled = request.liveActivitiesEnabled ?? existing?.liveActivitiesEnabled ?? true
		let accountId = request.accountId?.trimmingCharacters(in: .whitespacesAndNewlines)
		let normalizedAccountId = (accountId?.isEmpty == false) ? accountId : existing?.accountId
		let now = Date()

		let record = DeviceRecord(
			deviceId: request.deviceId,
			accountId: normalizedAccountId,
			platform: request.platform,
			environment: request.environment,
			deviceToken: request.deviceToken ?? existing?.deviceToken,
			liveActivityStartToken: request.liveActivityStartToken ?? existing?.liveActivityStartToken,
			liveActivitiesEnabled: liveActivitiesEnabled,
			topics: topics,
			updatedAt: now
		)
		snapshot.devices[request.deviceId] = record

		// Propagate preference changes to every other device sharing the same iCloud accountId.
		if let normalizedAccountId {
			for (id, var sibling) in snapshot.devices where id != request.deviceId && sibling.accountId == normalizedAccountId {
				sibling.topics = topics
				sibling.liveActivitiesEnabled = liveActivitiesEnabled
				sibling.updatedAt = now
				snapshot.devices[id] = sibling
			}
		}
		save()
	}

	func removeDevice(_ deviceId: String) -> Bool {
		let existed = snapshot.devices.removeValue(forKey: deviceId) != nil
		snapshot.activities = snapshot.activities.filter { $0.value.deviceId != deviceId }
		if existed { save() }
		return existed
	}

	func upsertActivityToken(_ request: ActivityRegistrationRequest) {
		let key = activityKey(eventId: request.eventId, deviceId: request.deviceId)
		snapshot.activities[key] = ActivityTokenRecord(
			deviceId: request.deviceId,
			eventId: request.eventId,
			activityPushToken: request.activityPushToken,
			environment: request.environment,
			updatedAt: Date()
		)
		save()
	}

	func removeActivityTokens(for eventId: String) {
		let before = snapshot.activities.count
		snapshot.activities = snapshot.activities.filter { $0.value.eventId != eventId }
		if snapshot.activities.count != before { save() }
	}

	func clearDeviceToken(_ token: String) {
		var changed = false
		for (id, var record) in snapshot.devices {
			if record.deviceToken == token {
				record.deviceToken = nil
				snapshot.devices[id] = record
				changed = true
			}
		}
		if changed { save() }
	}

	func clearLiveActivityStartToken(_ token: String) {
		var changed = false
		for (id, var record) in snapshot.devices {
			if record.liveActivityStartToken == token {
				record.liveActivityStartToken = nil
				snapshot.devices[id] = record
				changed = true
			}
		}
		if changed { save() }
	}

	func clearActivityPushToken(_ token: String) {
		let before = snapshot.activities.count
		snapshot.activities = snapshot.activities.filter { $0.value.activityPushToken != token }
		if snapshot.activities.count != before { save() }
	}

	func alertTargets(topic: String, environment: PushEnvironment?) -> [(token: String, environment: PushEnvironment)] {
		snapshot.devices.values.compactMap { device in
			guard let token = device.deviceToken, !token.isEmpty, device.topics.contains(topic) else { return nil }
			if let environment, device.environment != environment { return nil }
			return (token, device.environment)
		}
	}

	func liveActivityStartTargets(environment: PushEnvironment?) -> [(token: String, environment: PushEnvironment)] {
		snapshot.devices.values.compactMap { device in
			guard device.platform == .ios, device.liveActivitiesEnabled, let token = device.liveActivityStartToken, !token.isEmpty else { return nil }
			if let environment, device.environment != environment { return nil }
			return (token, device.environment)
		}
	}

	func liveActivityUpdateTargets(eventId: String, environment: PushEnvironment?) -> [(token: String, environment: PushEnvironment)] {
		snapshot.activities.values.compactMap { record in
			guard record.eventId == eventId else { return nil }
			if let environment, record.environment != environment { return nil }
			return (record.activityPushToken, record.environment)
		}
	}

	func counts() -> (devices: Int, liveActivities: Int) {
		(snapshot.devices.count, snapshot.activities.count)
	}

	func stats(apnsConfigured: Bool) -> StatsResponse {
		var byEnv: [String: Int] = [:]
		var byPlatform: [String: Int] = [:]
		var startTokens = 0
		for device in snapshot.devices.values {
			byEnv[device.environment.rawValue, default: 0] += 1
			byPlatform[device.platform.rawValue, default: 0] += 1
			if device.liveActivityStartToken != nil { startTokens += 1 }
		}
		var byEvent: [String: Int] = [:]
		for activity in snapshot.activities.values {
			byEvent[activity.eventId, default: 0] += 1
		}
		return StatsResponse(
			apnsConfigured: apnsConfigured,
			totalDevices: snapshot.devices.count,
			devicesByEnvironment: byEnv,
			devicesByPlatform: byPlatform,
			devicesWithLiveActivityStartToken: startTokens,
			activeLiveActivitiesByEvent: byEvent
		)
	}

	private func activityKey(eventId: String, deviceId: String) -> String {
		"\(eventId)::\(deviceId)"
	}

	private func save() {
		guard let fileURL else { return }
		do {
			let encoder = JSONEncoder()
			encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
			encoder.dateEncodingStrategy = .iso8601
			let data = try encoder.encode(snapshot)
			try data.write(to: fileURL, options: .atomic)
		} catch {
			logger.error("Failed to save state to \(fileURL.path): \(error)")
		}
	}
}
