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
	/// Shown on the privacy policy as the way to get in touch.
	var contactEmail: String?
	/// Why there's no `apns`, naming each variable that's missing or unreadable but never its value.
	var apnsProblems: [String] = []

	static func fromEnvironment(_ read: (String) -> String? = { Environment.get($0) }) -> ServerConfig {
		func env(_ key: String) -> String? {
			guard let value = read(key)?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else {
				return nil
			}
			return value
		}

		func readPEM(prefix: String) -> String? {
			// `base64` wraps its output on some systems, so line breaks inside the value are skipped.
			if let base64 = env("\(prefix)_PRIVATE_KEY_BASE64"), let data = Data(base64Encoded: base64, options: .ignoreUnknownCharacters), let decoded = String(data: data, encoding: .utf8) {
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

		var problems: [String] = []
		if apns == nil {
			if env("APNS_TEAM_ID") == nil { problems.append("APNS_TEAM_ID is missing") }
			if defaultKey == nil, sandboxKey == nil {
				if env("APNS_KEY_ID") == nil { problems.append("APNS_KEY_ID is missing") }
				if readPEM(prefix: "APNS") == nil {
					let given = ["APNS_PRIVATE_KEY_BASE64", "APNS_PRIVATE_KEY_PATH"].filter { env($0) != nil }
					problems.append(given.isEmpty
						? "no private key is set (APNS_PRIVATE_KEY_BASE64, APNS_PRIVATE_KEY or APNS_PRIVATE_KEY_PATH)"
						: "\(given.joined(separator: " and ")) is set but can't be read")
				}
			}
		}

		return ServerConfig(
			adminToken: adminToken,
			dataDirectory: dataDirectory,
			hostname: hostname,
			port: port,
			apns: apns,
			contactEmail: env("POMOLOGY_CONTACT_EMAIL"),
			apnsProblems: problems
		)
	}
}
