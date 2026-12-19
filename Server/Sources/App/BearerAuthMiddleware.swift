import Foundation
import Vapor

/// Protects `/v1/admin/*` routes with a shared bearer token.
struct BearerAuthMiddleware: AsyncMiddleware {
	let expectedToken: String?

	func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
		guard let expectedToken else {
			return try await next.respond(to: request)
		}
		guard let auth = request.headers.bearerAuthorization, constantTimeEquals(auth.token, expectedToken) else {
			throw Abort(.unauthorized, reason: "Missing or invalid bearer token.")
		}
		return try await next.respond(to: request)
	}

	private func constantTimeEquals(_ a: String, _ b: String) -> Bool {
		let aBytes = Array(a.utf8)
		let bBytes = Array(b.utf8)
		guard aBytes.count == bBytes.count else { return false }
		var diff: UInt8 = 0
		for index in aBytes.indices {
			diff |= aBytes[index] ^ bBytes[index]
		}
		return diff == 0
	}
}
