#if os(iOS)
	import ActivityKit
	import Foundation

	/// Shared between the app and the widget extension for Apple event Live Activities.
	/// The JSON shape of `ContentState` matches the APNs payload sent by the Pomology push server.
	nonisolated struct EventActivityAttributes: ActivityAttributes {
		enum Phase: String, Codable, Hashable, Sendable {
			case upcoming
			case live
			case ended
		}

		struct ContentState: Codable, Hashable, Sendable {
			var phase: Phase
			/// Short status line, such as "Starting soon", "Tim Cook on stage", or "Event concluded".
			var status: String
			/// Latest major announcement headline, if any.
			var headline: String?
			/// How many announcements have been made so far.
			var announcementCount: Int
			/// Expected or actual end time.
			var endsAt: Date?
		}

		let eventID: String
		let title: String
		/// Apple's own name or tagline, such as "Glowtime".
		let eventName: String?
		let format: EventFormat
		let startsAt: Date
		let watchURL: URL?
	}
#endif
