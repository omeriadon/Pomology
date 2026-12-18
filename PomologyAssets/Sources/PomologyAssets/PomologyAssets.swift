import Foundation
import iPadAssets
import iPadWallpaperAssets
import iPhoneAssets
import iPhoneWallpaperAssets
import MacAssets
import MacWallpaperAssets
import SystemWallpaperAssets
import WatchAssets
import WatchBandsAssets

public enum PomologyAssets {
	/// The bundle that holds the named asset.
	public static func bundle(for asset: String) -> Bundle {
		if asset.hasPrefix("Wallpapers/iPhone/") { return iPhoneWallpaperAssets.bundle }
		if asset.hasPrefix("Wallpapers/iPad/") { return iPadWallpaperAssets.bundle }
		if asset.hasPrefix("Wallpapers/Mac/") { return MacWallpaperAssets.bundle }
		if asset.hasPrefix("Wallpapers/Systems/") { return SystemWallpaperAssets.bundle }
		if asset.hasPrefix("Devices/Watch/Bands/") { return WatchBandsAssets.bundle }
		if asset.hasPrefix("Devices/Watch/") { return WatchAssets.bundle }
		if asset.hasPrefix("Devices/iPhone/") { return iPhoneAssets.bundle }
		if asset.hasPrefix("Devices/iPad/") { return iPadAssets.bundle }
		if asset.hasPrefix("Devices/Mac/") { return MacAssets.bundle }
		return .main
	}

	/// The file URL for an asset copied verbatim into its `PomologyAssets` target bundle,
	/// or `nil` if the asset lives in `Special/Assets.xcassets` (`.main`).
	public static func fileURL(for asset: String) -> URL? {
		let targetBundle = bundle(for: asset)
		guard targetBundle != .main, let base = targetBundle.resourceURL else { return nil }
		let stem = base.appendingPathComponent(asset)
		for ext in ["heic", "jpg", "jpeg", "png"] {
			let candidate = stem.appendingPathExtension(ext)
			if FileManager.default.fileExists(atPath: candidate.path) {
				return candidate
			}
		}
		return nil
	}
}
