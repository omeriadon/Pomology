import Vapor

public func configure(_ app: Application) async throws {
	try await configure(app, config: .fromEnvironment(), pushSender: nil)
}

func configure(_ app: Application, config: ServerConfig, pushSender: (any PushSender)?) async throws {
	if config.adminToken == nil {
		if app.environment.isRelease {
			throw Abort(.internalServerError, reason: "POMOLOGY_ADMIN_TOKEN must be set in production.")
		}
		app.logger.warning("POMOLOGY_ADMIN_TOKEN is not set: /v1/admin/* routes are unauthenticated.")
	}

	if config.contactEmail == nil {
		app.logger.warning("POMOLOGY_CONTACT_EMAIL is not set: the privacy policy has no email address on it.")
	}

	let sender: any PushSender
	if let pushSender {
		sender = pushSender
	} else {
		sender = try LiveAPNSSender(config: config.apns, logger: app.logger)
		if !sender.isConfigured {
			app.logger.warning("APNs is not configured: \(config.apnsProblems.joined(separator: "; ")). Device registration works, but sending pushes will return 503.")
		}
	}

	app.lifecycle.use(APNSShutdownHandler(sender: sender))
	app.http.server.configuration.hostname = config.hostname
	app.http.server.configuration.port = config.port

	let store = DeviceStore(dataDirectory: config.dataDirectory, logger: app.logger)
	try routes(app, config: config, store: store, pushSender: sender)
}

private struct APNSShutdownHandler: LifecycleHandler {
	let sender: any PushSender

	func shutdownAsync(_: Application) async {
		await sender.shutdown()
	}
}
