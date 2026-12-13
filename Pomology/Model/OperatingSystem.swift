import Foundation

/// One major version of one platform, from `Data/Systems`.
nonisolated struct OperatingSystem: Decodable, Hashable, Identifiable, Sendable {
	/// In the order they're listed within a year.
	enum Platform: String, Decodable, CaseIterable, Sendable {
		case iOS, iPadOS, macOS, watchOS
	}

	struct Icon: Decodable, Hashable, Sendable {
		/// `nil` when Apple doesn't publish a matching one.
		let value: URL?
		/// A copy in Assets.xcassets, for when Apple has taken its image down.
		let asset: String?
	}

	/// Where an OS sits, without the point release: "iOS 27.1" is iOS 27.
	struct Version: Hashable, Sendable {
		let platform: Platform
		let major: Int

		init(platform: Platform, major: Int) {
			self.platform = platform
			self.major = major
		}

		init?(_ text: String) {
			let words = text.split(separator: " ")
			guard words.count == 2,
			      let platform = Platform(rawValue: String(words[0])),
			      let major = words[1].split(separator: ".").first.flatMap({ Int($0) })
			else { return nil }
			self.init(platform: platform, major: major)
		}
	}

	let id: String
	let platform: Platform
	/// The major version number.
	let version: Int
	/// Only where Apple gives one, such as Sequoia.
	let name: Spec?
	/// The date it was announced, in Australia.
	let introduced: Spec
	let released: Spec
	let icon: Icon
	let sources: [String: Source]

	var title: String {
		["\(platform.rawValue) \(version)", name?.value.string].compactMap(\.self).joined(separator: " ")
	}

	var year: Int? { introduced.value.string.flatMap { Int($0.prefix(4)) } }
	var key: Version { Version(platform: platform, major: version) }
}
