import Foundation

/// One stock Apple wallpaper, deduplicated across every device and OS that shipped with it.
nonisolated struct Wallpaper: Decodable, Hashable, Identifiable, Sendable {
	enum Group: String, Decodable, Hashable, CaseIterable, Identifiable, Sendable {
		case iphone, ipad, mac, ios, macos

		var id: Self { self }

		var title: String {
			switch self {
				case .iphone: String(localized: "iPhone")
				case .ipad: String(localized: "iPad")
				case .mac: String(localized: "Mac")
				case .ios: String(localized: "iOS & iPadOS")
				case .macos: String(localized: "macOS")
			}
		}

		var symbol: String {
			switch self {
				case .iphone: "iphone"
				case .ipad: "ipad"
				case .mac: "laptopcomputer"
				case .ios: "apps.iphone"
				case .macos: "macwindow"
			}
		}
	}

	let id: String
	let name: String
	/// The primary (Light or default) imageset name, downloaded from the published catalogue.
	let asset: String
	/// The Dark appearance imageset name, when Apple shipped a separate dark variant.
	let darkAsset: String?
	/// Device IDs that shipped with this wallpaper.
	let devices: [String]?
	/// Operating system IDs that shipped with this wallpaper.
	let systems: [String]?
	let year: Int?

	var deviceIDs: [String] { devices ?? [] }
	var systemIDs: [String] { systems ?? [] }
	var hasDarkVariant: Bool { darkAsset != nil }
}

/// One collection of wallpapers from `Data/Wallpapers`.
nonisolated struct WallpaperCollection: Decodable, Hashable, Identifiable, Sendable {
	let id: String
	let title: String
	let group: Wallpaper.Group
	let wallpapers: [Wallpaper]
}
