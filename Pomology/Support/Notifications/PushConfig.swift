import Defaults
import Foundation

/// Reminder lead times for upcoming Apple events.
nonisolated enum EventReminderOffset: String, CaseIterable, Identifiable, Codable, Hashable, Defaults.Serializable, Sendable {
	case twoWeeks = "2w"
	case oneWeek = "1w"
	case twoDays = "2d"
	case oneDay = "1d"
	case fiveHours = "5h"
	case twoHours = "2h"
	case oneHour = "1h"
	case thirtyMinutes = "30m"
	case fifteenMinutes = "15m"
	case tenMinutes = "10m"
	case fiveMinutes = "5m"
	case atStart = "0m"

	var id: Self { self }

	var title: String {
		switch self {
			case .twoWeeks: String(localized: "2 weeks before")
			case .oneWeek: String(localized: "1 week before")
			case .twoDays: String(localized: "2 days before")
			case .oneDay: String(localized: "1 day before")
			case .fiveHours: String(localized: "5 hours before")
			case .twoHours: String(localized: "2 hours before")
			case .oneHour: String(localized: "1 hour before")
			case .thirtyMinutes: String(localized: "30 minutes before")
			case .fifteenMinutes: String(localized: "15 minutes before")
			case .tenMinutes: String(localized: "10 minutes before")
			case .fiveMinutes: String(localized: "5 minutes before")
			case .atStart: String(localized: "At start")
		}
	}

	var shortTitle: String {
		switch self {
			case .twoWeeks: "2w"
			case .oneWeek: "1w"
			case .twoDays: "2d"
			case .oneDay: "1d"
			case .fiveHours: "5h"
			case .twoHours: "2h"
			case .oneHour: "1h"
			case .thirtyMinutes: "30m"
			case .fifteenMinutes: "15m"
			case .tenMinutes: "10m"
			case .fiveMinutes: "5m"
			case .atStart: "Start"
		}
	}
}

/// Reminder lead times for product press releases and device public availability.
nonisolated enum ReleaseReminderOffset: String, CaseIterable, Identifiable, Codable, Hashable, Defaults.Serializable, Sendable {
	case oneDay = "1d"
	case now = "0m"

	var id: Self { self }

	var title: String {
		switch self {
			case .oneDay: String(localized: "1 day before")
			case .now: String(localized: "Now")
		}
	}
}

/// Which OS builds trigger a notification, for every platform the person follows.
nonisolated enum OSNotificationLevel: String, CaseIterable, Identifiable, Codable, Hashable, Defaults.Serializable, Sendable {
	case publicOnly
	case publicBeta
	case developerBeta

	var id: Self { self }

	var title: String {
		switch self {
			case .publicOnly: String(localized: "Public Releases")
			case .publicBeta: String(localized: "Public + Public Betas")
			case .developerBeta: String(localized: "Public + All Betas")
		}
	}
}

/// Configuration and stored preferences for the Pomology APNs push server.
nonisolated enum PushConfig {
	/// Default base URL of the deployed Pomology Vapor push server (e.g. `https://push.pomology.app`).
	static let defaultServerURL = "https://pomology.adonis.pt"
	/// The privacy policy, which the same server hosts. App Store Connect links to it too.
	static let privacyPolicyURL = URL(string: "\(defaultServerURL)/privacy")!

	enum Environment: String, Codable, Sendable {
		case development
		case production

		static var current: Self {
			#if DEBUG
				.development
			#else
				.production
			#endif
		}
	}

	enum Platform: String, Codable, Sendable {
		case ios
		case macos

		static var current: Self {
			#if os(macOS)
				.macos
			#else
				.ios
			#endif
		}
	}
}

nonisolated extension Defaults.Keys {
	/// Stable per-device identifier so each iPhone, iPad, and Mac keeps its own APNs token on the server.
	static let pushDeviceID = Key<String>("pushDeviceID", default: "")
	/// iCloud-synced identifier grouping all of one person's devices so notification toggles apply to all of them at once.
	static let pushAccountID = Key<String>("pushAccountID", default: "", iCloud: true)

	/// Apple leadership changes.
	static let notifyLeadershipChanges = Key<Bool>("notifyLeadershipChanges", default: true, iCloud: true)
	/// Upcoming Apple event reminder intervals. Having any selected also subscribes to confirmed event alerts.
	static let notifyEventReminderOffsets = Key<Set<EventReminderOffset>>(
		"notifyEventReminderOffsets",
		default: [.oneDay, .fifteenMinutes, .atStart],
		iCloud: true
	)
	/// Product press release reminder intervals. Having any selected also subscribes to confirmed press release alerts.
	static let notifyPressReleaseOffsets = Key<Set<ReleaseReminderOffset>>(
		"notifyPressReleaseOffsets",
		default: [.oneDay, .now],
		iCloud: true
	)
	/// New device public availability reminder intervals.
	static let notifyAvailabilityOffsets = Key<Set<ReleaseReminderOffset>>(
		"notifyAvailabilityOffsets",
		default: [.oneDay, .now],
		iCloud: true
	)
	/// The platforms to notify about, as `BetaTimeline.Platform.rawValue`.
	static let notifyOSPlatforms = Key<Set<String>>(
		"notifyOSPlatforms",
		default: Set(BetaTimeline.Platform.allCases.map(\.rawValue)),
		iCloud: true
	)
	/// Which builds to notify about, shared by every platform in `notifyOSPlatforms`.
	static let notifyOSLevel = Key<OSNotificationLevel>("notifyOSLevel", default: .publicOnly, iCloud: true)
	/// Live Activities for Apple events (not public releases).
	static let liveActivitiesEnabled = Key<Bool>("liveActivitiesEnabled", default: true, iCloud: true)
}
