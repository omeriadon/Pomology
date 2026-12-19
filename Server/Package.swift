// swift-tools-version:6.2
import PackageDescription

let package = Package(
	name: "pomology-server",
	platforms: [
		.macOS(.v15),
	],
	dependencies: [
		// 💧 A server-side Swift web framework.
		.package(url: "https://github.com/vapor/vapor.git", from: "4.115.0"),
		// Apple Push Notification service client (alerts + Live Activities).
		.package(url: "https://github.com/swift-server-community/APNSwift.git", from: "8.0.0"),
	],
	targets: [
		.executableTarget(
			name: "App",
			dependencies: [
				.product(name: "Vapor", package: "vapor"),
				.product(name: "APNS", package: "APNSwift"),
				.product(name: "APNSCore", package: "APNSwift"),
			],
			swiftSettings: swiftSettings
		),
		.testTarget(
			name: "AppTests",
			dependencies: [
				.target(name: "App"),
				.product(name: "VaporTesting", package: "vapor"),
			],
			swiftSettings: swiftSettings
		),
	]
)

var swiftSettings: [SwiftSetting] {
	[
		.enableUpcomingFeature("ExistentialAny"),
	]
}
