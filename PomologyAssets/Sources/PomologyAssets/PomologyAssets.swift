import Foundation
import iPadAssets
import iPhoneAssets
import MacAssets
import WatchAssets
import WatchBandsAssets

public enum PomologyAssets {
	/// The bundle that holds the named asset.
	public static func bundle(for asset: String) -> Bundle {
		if asset.hasPrefix("Devices/Watch/Bands/") { return WatchBandsAssets.bundle }
		if asset.hasPrefix("Devices/Watch/") { return WatchAssets.bundle }
		if asset.hasPrefix("Devices/iPhone/") { return iPhoneAssets.bundle }
		if asset.hasPrefix("Devices/iPad/") { return iPadAssets.bundle }
		if asset.hasPrefix("Devices/Mac/") { return MacAssets.bundle }
		return .main
	}
}
