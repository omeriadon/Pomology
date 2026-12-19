import Defaults
import Foundation

/// Configuration and stored preferences for the Pomology APNs push server.
nonisolated enum PushConfig {
	/// Default base URL of the deployed Pomology Vapor push server (e.g. `https://push.pomology.app`).
	/// Set this once your Dokploy service has a domain, or override it in Settings.
	static let defaultServerURL = ""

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
	/// Optional override for the push server URL (empty uses `PushConfig.defaultServerURL`).
	static let pushServerURL = Key<String>("pushServerURL", default: "")
	static let notifyEventConfirmed = Key<Bool>("notifyEventConfirmed", default: true, iCloud: true)
	static let notifyEventReminders = Key<Bool>("notifyEventReminders", default: true, iCloud: true)
	static let notifyEventLive = Key<Bool>("notifyEventLive", default: true, iCloud: true)
	static let liveActivitiesEnabled = Key<Bool>("liveActivitiesEnabled", default: true, iCloud: true)
}
