import Foundation
import Vapor

struct ServerConfig: Sendable {
	struct APNSKey: Sendable {
		let keyID: String
		let privateKeyPEM: String
	}

	struct APNS: Sendable {
		let teamID: String
		let bundleID: String
		let production: APNSKey?
		let sandbox: APNSKey?

		var isConfigured: Bool { production != nil || sandbox != nil }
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

		func readPEM(prefix: String) -> String? {
			if let base64 = env("\(prefix)_PRIVATE_KEY_BASE64"), let data = Data(base64Encoded: base64), let decoded = String(data: data, encoding: .utf8) {
				return decoded
			}
			if let raw = env("\(prefix)_PRIVATE_KEY") {
				return raw.replacingOccurrences(of: "\\n", with: "\n")
			}
			if let path = env("\(prefix)_PRIVATE_KEY_PATH"), let contents = try? String(contentsOfFile: path, encoding: .utf8) {
				return contents
			}
			return nil
		}

		let adminToken = env("POMOLOGY_ADMIN_TOKEN")
		let dataDirectory = env("POMOLOGY_DATA_DIR") ?? "./data"
		let hostname = env("HOST") ?? "127.0.0.1"
		let port = env("PORT").flatMap(Int.init) ?? 8080
		let bundleID = env("APNS_BUNDLE_ID") ?? "omeriadon.Pomology"

		let defaultKey: APNSKey? = if let keyID = env("APNS_KEY_ID"), let pem = readPEM(prefix: "APNS") {
			APNSKey(keyID: keyID, privateKeyPEM: pem)
		} else {
			nil
		}
		let sandboxKey: APNSKey? = if let keyID = env("APNS_SANDBOX_KEY_ID"), let pem = readPEM(prefix: "APNS_SANDBOX") {
			APNSKey(keyID: keyID, privateKeyPEM: pem)
		} else {
			defaultKey
		}

		let apns: APNS? = if let teamID = env("APNS_TEAM_ID"), defaultKey != nil || sandboxKey != nil {
			APNS(teamID: teamID, bundleID: bundleID, production: defaultKey, sandbox: sandboxKey)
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
