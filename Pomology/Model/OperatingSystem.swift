import Foundation

/// One major version of one platform, from `Data/Systems`.
nonisolated struct OperatingSystem: Decodable, Hashable, Identifiable, Sendable {
	/// In the order they're listed within a year.
	enum Platform: String, Codable, CaseIterable, Sendable {
		case iOS, iPadOS, macOS, watchOS, tvOS, visionOS
	}

	struct Icon: Decodable, Hashable, Sendable {
		/// `nil` when Apple doesn't publish a matching one.
		let value: URL?
		/// A copy in Assets.xcassets, for when Apple has taken its image down.
		let asset: String?
		/// The asset has its own dark version.
		let darkVariant: Bool?
	}

	/// Where an OS sits, without the point release: "iOS 27.1" is iOS 27.
	/// Before macOS 11, the second number was the major one, so "macOS 10.14.6" is macOS 10.14.
	struct Version: Hashable, Sendable {
		let platform: Platform
		let major: Int
		/// macOS 10 only.
		let minor: Int?

		init(platform: Platform, major: Int, minor: Int? = nil) {
			self.platform = platform
			self.major = major
			self.minor = minor
		}

		init?(_ text: String) {
			// iOS was called iPhone OS until iOS 4, and both are one line.
			let text = text.hasPrefix("iPhone OS ") ? "iOS " + text.dropFirst("iPhone OS ".count) : text
			let words = text.split(separator: " ")
			guard words.count == 2,
			      let platform = Platform(rawValue: String(words[0]))
			else { return nil }
			let numbers = words[1].split(separator: ".").map { Int($0) }
			guard let first = numbers.first, let major = first else { return nil }
			if platform == .macOS, major == 10 {
				guard numbers.count > 1, let minor = numbers[1] else { return nil }
				self.init(platform: platform, major: major, minor: minor)
			} else {
				self.init(platform: platform, major: major)
			}
		}

		/// How two versions of one line compare: macOS 10.15 comes before macOS 11.
		var rank: Int {
			major * 100 + (minor ?? 0)
		}

		/// The number it's known by, such as 18 or 10.14.
		var number: String {
			minor.map { "\(major).\($0)" } ?? String(major)
		}
	}

	let id: String
	let platform: Platform
	/// The major version number.
	let version: Int
	/// macOS 10 only, where the second number was the major one.
	let minor: Int?
	/// Only where Apple gives one, such as Sequoia.
	let name: Spec?
	/// The date it was announced, in Australia.
	let introduced: Spec
	let released: Spec
	var icon: Icon
	/// The main things this version added, most important first.
	var features: [PastEvent.Highlight]?
	let sources: [String: Source]

	var title: String {
		["\(brand) \(key.number)", name?.value.string].compactMap(\.self).joined(separator: " ")
	}

	/// What Apple called the platform at the time: Mac OS X until 10.7, then OS X until 10.11.
	var brand: String {
		guard platform == .macOS, let minor else { return platform.rawValue }
		switch minor {
			case ...7: return "Mac OS X"
			case ...11: return "OS X"
			default: return platform.rawValue
		}
	}

	var year: Int? { introduced.value.string.flatMap { Int($0.prefix(4)) } }
	var key: Version { Version(platform: platform, major: version, minor: minor) }
}
