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
			resources: [.process("Assets.xcassets")]
		),
		.target(
			name: "iPadAssets",
			resources: [.process("Assets.xcassets")]
		),
		.target(
			name: "MacAssets",
			resources: [.process("Assets.xcassets")]
		),
		.target(
			name: "WatchAssets",
			resources: [.process("Assets.xcassets")]
		),
		.target(
			name: "WatchBandsAssets",
			resources: [.process("Assets.xcassets")]
		),
		.target(
			name: "iPhoneWallpaperAssets",
			resources: [.process("Assets.xcassets")]
		),
		.target(
			name: "iPadWallpaperAssets",
			resources: [.process("Assets.xcassets")]
		),
		.target(
			name: "MacWallpaperAssets",
			resources: [.process("Assets.xcassets")]
		),
		.target(
			name: "SystemWallpaperAssets",
			resources: [.process("Assets.xcassets")]
		),
	]
)
