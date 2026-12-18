// swift-tools-version: 6.2
import PackageDescription

let package = Package(
	name: "PomologyAssets",
	platforms: [.iOS("27.0"), .macOS("27.0")],
	products: [
		.library(name: "PomologyAssets", targets: ["PomologyAssets"]),
	],
	targets: [
		.target(
			name: "PomologyAssets",
			dependencies: [
				"iPhoneAssets",
				"iPadAssets",
				"MacAssets",
				"WatchAssets",
				"WatchBandsAssets",
				"iPhoneWallpaperAssets",
				"iPadWallpaperAssets",
				"MacWallpaperAssets",
				"SystemWallpaperAssets",
			]
		),
		.target(
			name: "iPhoneAssets",
			resources: [.copy("Devices")]
		),
		.target(
			name: "iPadAssets",
			resources: [.copy("Devices")]
		),
		.target(
			name: "MacAssets",
			resources: [.copy("Devices")]
		),
		.target(
			name: "WatchAssets",
			resources: [.copy("Devices")]
		),
		.target(
			name: "WatchBandsAssets",
			resources: [.copy("Devices")]
		),
		.target(
			name: "iPhoneWallpaperAssets",
			resources: [.copy("Wallpapers")]
		),
		.target(
			name: "iPadWallpaperAssets",
			resources: [.copy("Wallpapers")]
		),
		.target(
			name: "MacWallpaperAssets",
			resources: [.copy("Wallpapers")]
		),
		.target(
			name: "SystemWallpaperAssets",
			resources: [.copy("Wallpapers")]
		),
	]
)
