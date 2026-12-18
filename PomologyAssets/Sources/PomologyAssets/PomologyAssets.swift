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
}
