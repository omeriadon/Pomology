import Foundation
import Vapor

struct ServerConfig: Sendable {
	struct APNS: Sendable {
		let keyID: String
		let teamID: String
		let bundleID: String
		let privateKeyPEM: String
	}

	let adminToken: String?
	let dataDirectory: String
	let hostname: String
	let port: Int
	let apns: APNS?

	static func fromEnvironment() -> ServerConfig {
		func env(_ key: String) -> String? {
			guard let value = Environment.get(key)?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else {
				return nil
			}
			return value
		}

		let adminToken = env("POMOLOGY_ADMIN_TOKEN")
		let dataDirectory = env("POMOLOGY_DATA_DIR") ?? "./data"
		let hostname = env("HOST") ?? "127.0.0.1"
		let port = env("PORT").flatMap(Int.init) ?? 8080
		let bundleID = env("APNS_BUNDLE_ID") ?? "omeriadon.Pomology"

		let privateKeyPEM: String? = if let base64 = env("APNS_PRIVATE_KEY_BASE64"), let data = Data(base64Encoded: base64), let decoded = String(data: data, encoding: .utf8) {
			decoded
		} else if let raw = env("APNS_PRIVATE_KEY") {
			raw.replacingOccurrences(of: "\\n", with: "\n")
		} else if let path = env("APNS_PRIVATE_KEY_PATH"), let contents = try? String(contentsOfFile: path, encoding: .utf8) {
			contents
		} else {
			nil
		}

		let apns: APNS? = if let keyID = env("APNS_KEY_ID"), let teamID = env("APNS_TEAM_ID"), let privateKeyPEM {
			APNS(keyID: keyID, teamID: teamID, bundleID: bundleID, privateKeyPEM: privateKeyPEM)
		} else {
			nil
		}

		return ServerConfig(
			adminToken: adminToken,
			dataDirectory: dataDirectory,
			hostname: hostname,
			port: port,
			apns: apns
		)
	}
}
