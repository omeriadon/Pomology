import AppIntents
import Foundation

// Tools that answer questions about the catalogue. Every answer comes from the catalogue's own values:
// an unknown value is reported as unknown, and nothing is estimated.

// MARK: Get Spec

@available(iOS 27.3, macOS 27.3, *)
@AppIntent(.tool)
struct GetSpecIntent: AppIntent {
	static let title: LocalizedStringResource = "Get Spec"
	static let description = IntentDescription("Looks up one spec of an Apple device, such as its weight, screen size, refresh rate, battery life or launch price. Says so when the catalogue doesn't know the value.")

	@Parameter(title: "Device", description: "The Apple device to look up, such as iPhone 16 Pro or MacBook Air 13-inch (M5).", requestValueDialog: "Which device?")
	var device: DeviceEntity

	@Parameter(title: "Spec", description: "The spec to look up, such as Weight, Max Refresh Rate or Battery Life.", requestValueDialog: "Which spec?")
	var spec: SpecEntity

	static var parameterSummary: some ParameterSummary {
		Summary("Get \(\.$spec) of \(\.$device)")
	}

	@MainActor
	func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
		let catalogue = Catalogue.bundled
		guard let found = catalogue.device(device.id) else { throw PomologyError("I couldn't find that device in the catalogue.") }
		guard let property = catalogue.properties.first(where: { $0.key == spec.id }) else { throw PomologyError("I couldn't find that spec in the catalogue.") }
		let text = GetSpecIntent.answer(for: property, of: found, in: catalogue)
		return .result(value: text, dialog: IntentDialog(text: text))
	}

	@MainActor
	static func answer(for property: Property, of device: Device, in catalogue: Catalogue) -> String {
		guard property.applies(to: device.category) else {
			return "\(property.label) doesn't apply to \(device.deviceCategory?.title ?? device.category) devices, so there's no value for the \(device.name)."
		}
		let rows = catalogue.rows(for: device).filter { $0.property.key == property.key }
		guard !rows.isEmpty else {
			return "Pomology doesn't list \(property.label) for the \(device.name)."
		}
		let known = rows.filter(\.isKnown)
		if known.isEmpty {
			return "The \(property.label) of the \(device.name) is unknown. Pomology hasn't found a source for it, so I won't guess."
		}
		var text: String
		if rows.count == 1, let row = rows.first {
			text = "The \(device.name) has a \(property.label) of \(Answer.text(row))."
		} else {
			let lines = rows.map { row in
				"\(row.group ?? row.label): \(row.isKnown ? Answer.text(row) : "unknown")"
			}
			text = "\(property.label) for the \(device.name): " + lines.joined(separator: "; ") + "."
		}
		if let source = Answer.source(of: known) { text += " " + source }
		return text
	}
}

// MARK: Find Devices

@available(iOS 27.3, macOS 27.3, *)
@AppIntent(.tool)
struct FindDevicesIntent: AppIntent {
	static let title: LocalizedStringResource = "Find Devices"
	static let description = IntentDescription("Finds Apple devices that match a description, such as iPads released since 2021 with a 120 Hz screen for under $1,500. Devices whose value for the asked-about spec or price is unknown are left out and counted.")

	@Parameter(title: "Filter", description: "What the devices must match: their kind, release years, launch price in the region picked in Settings, and optionally one spec.")
	var filter: DeviceFilter

	@MainActor
	func perform() async throws -> some IntentResult & ReturnsValue<[DeviceEntity]> & ProvidesDialog {
		let outcome = DeviceFiltering.apply(filter, in: .bundled)
		if let problem = outcome.problem { throw PomologyError(problem) }
		let limit = 30
		let sorted = outcome.devices.sorted { ($0.released ?? "") > ($1.released ?? "") }
		var text: String
		if sorted.isEmpty {
			text = "No devices in the catalogue match \(filter.summary)."
		} else {
			let names = sorted.prefix(limit).map(\.name).joined(separator: ", ")
			text = "\(sorted.count) \(sorted.count == 1 ? "device matches" : "devices match") \(filter.summary), newest first: \(names)"
			text += sorted.count > limit ? " and \(sorted.count - limit) more." : "."
		}
		if outcome.unknown > 0 {
			text += " \(outcome.unknown) \(outcome.unknown == 1 ? "device was" : "devices were") left out because the catalogue doesn't know the value being compared."
		}
		return .result(value: sorted.prefix(limit).map(DeviceEntity.init), dialog: IntentDialog(text: text))
	}
}

// MARK: Compare Devices

@available(iOS 27.3, macOS 27.3, *)
@AppIntent(.tool)
struct CompareDevicesIntent: AppIntent {
	static let title: LocalizedStringResource = "Compare Devices"
	static let description = IntentDescription("Compares two or more Apple devices, either on one spec or on the specs where they differ. Can also open the Compare screen in the app, for up to three devices of the same kind.")
	static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

	@Parameter(title: "Devices", description: "Two or more Apple devices to compare, such as iPhone 16 and iPhone 16 Pro.")
	var devices: [DeviceEntity]

	@Parameter(title: "Spec", description: "A single spec to compare, such as Weight or Battery Life. Leave empty to compare every main spec where the devices differ.")
	var spec: SpecEntity?

	@Parameter(title: "Open in App", description: "True to also show the devices on the Compare screen in the app. Only works for up to three devices of the same kind.", default: false)
	var openInApp: Bool

	@MainActor
	func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
		let catalogue = Catalogue.bundled
		let found = devices.compactMap { catalogue.device($0.id) }
		guard found.count >= 2 else { throw PomologyError("I need at least two devices to compare.") }
		var text = if let spec, let property = catalogue.properties.first(where: { $0.key == spec.id }) {
			Self.compare(property: property, devices: found, in: catalogue)
		} else {
			Self.compareDifferences(found, in: catalogue)
		}
		if openInApp {
			let kinds = Set(found.map(\.category))
			if kinds.count == 1, found.count <= Browser.maximumCompared {
				if systemContext.currentMode == .background, systemContext.currentMode.canContinueInForeground {
					try await continueInForeground(alwaysConfirm: false)
				}
				AppBridge.compare(found)
				text += " I've opened them in Compare."
			} else {
				text += " The Compare screen only fits up to \(Browser.maximumCompared) devices of the same kind, so I didn't open it."
			}
		}
		return .result(value: text, dialog: IntentDialog(text: text))
	}

	@MainActor
	private static func value(of property: Property, for device: Device, in catalogue: Catalogue) -> (text: String, row: SpecRow?) {
		let rows = catalogue.rows(for: device).filter { $0.property.key == property.key }
		guard let row = rows.first(where: \.isKnown) ?? rows.first else { return ("not listed", nil) }
		return (row.isKnown ? Answer.text(row) : "unknown", row)
	}

	@MainActor
	private static func compare(property: Property, devices: [Device], in catalogue: Catalogue) -> String {
		let values = devices.map { ($0, value(of: property, for: $0, in: catalogue)) }
		var text = "\(property.label): " + values.map { "\($0.name) \($1.text)" }.joined(separator: "; ") + "."
		let ranked = values.compactMap { device, value in value.row?.isKnown == true ? value.row?.rank.map { (device, $0) } : nil }
		if let better = property.better, ranked.count >= 2, Set(ranked.map(\.1)).count > 1 {
			let best = better == .higher ? ranked.max { $0.1 < $1.1 } : ranked.min { $0.1 < $1.1 }
			if let best { text += " \(best.0.name) is \(better == .higher ? "higher" : "lower")." }
		}
		let unknown = values.filter { $0.1.text == "unknown" || $0.1.text == "not listed" }
		if !unknown.isEmpty { text += " Where it says unknown or not listed, the catalogue has no value, so I can't compare it." }
		if let source = Answer.source(of: values.compactMap(\.1.row)) { text += " " + source }
		return text
	}

	@MainActor
	private static func compareDifferences(_ devices: [Device], in catalogue: Catalogue) -> String {
		var lines: [String] = []
		let ids = catalogue.rows(for: devices[0]).filter { $0.group == nil && $0.property.level == .simple }.map(\.id)
		for id in ids {
			let rows = devices.map { catalogue.row(id, for: $0) }
			let known = rows.compactMap(\.self).filter(\.isKnown)
			guard known.count >= 2, Set(known.map { Answer.text($0) }).count > 1, let first = known.first else { continue }
			let values = zip(devices, rows).map { device, row in "\(device.name) \(row.map { $0.isKnown ? Answer.text($0) : "unknown" } ?? "not listed")" }
			lines.append("\(first.label): " + values.joined(separator: "; "))
			if lines.count == 8 { break }
		}
		if lines.isEmpty { return "The catalogue shows no differences in the main specs it knows for these devices." }
		return "Where \(devices.map(\.name).joined(separator: ", ")) differ: " + lines.joined(separator: ". ") + "."
	}
}

// MARK: Check OS Support

@available(iOS 27.3, macOS 27.3, *)
@AppIntent(.tool)
struct CheckOSSupportIntent: AppIntent {
	static let title: LocalizedStringResource = "Check OS Support"
	static let description = IntentDescription("Says whether an Apple device can run a version of iOS, iPadOS, macOS, watchOS, tvOS or visionOS, using the version it launched with and the newest it runs.")

	@Parameter(title: "Device", description: "The Apple device to check, such as iPhone XR.", requestValueDialog: "Which device?")
	var device: DeviceEntity

	@Parameter(title: "Operating System", description: "The system version to check, such as iOS 27 or macOS 26.", requestValueDialog: "Which operating system?")
	var system: OperatingSystemEntity

	@MainActor
	func perform() async throws -> some IntentResult & ReturnsValue<Bool> & ProvidesDialog {
		let catalogue = Catalogue.bundled
		guard let found = catalogue.device(device.id), let os = catalogue.system(system.id) else {
			throw PomologyError("I couldn't find that device or system in the catalogue.")
		}
		let launch = found.specs["launchOS"]?.value.string
		let latest = found.specs["latestOS"]?.value.string
		guard let launch, let latest else {
			let text = "Pomology doesn't know which systems the \(found.name) runs, so I can't say whether it runs \(os.title)."
			return .result(value: false, dialog: IntentDialog(text: text))
		}
		let supported = catalogue.devices(supporting: os).contains { $0.id == found.id }
		let text = supported
			? "Yes. The \(found.name) runs \(os.title). It launched with \(launch), and the newest it runs is \(latest)."
			: "No. The \(found.name) doesn't run \(os.title). It launched with \(launch), and the newest it runs is \(latest)."
		return .result(value: supported, dialog: IntentDialog(text: text))
	}
}

// MARK: Identify Device

@available(iOS 27.3, macOS 27.3, *)
@AppIntent(.tool)
struct IdentifyDeviceIntent: AppIntent {
	static let title: LocalizedStringResource = "Identify Device"
	static let description = IntentDescription("Finds which Apple device has a model number, such as A2848, or a model identifier, such as iPhone15,2. Both are found in Settings, General, About, or printed on the device.")

	@Parameter(title: "Model Number or Identifier", description: "A model number written as the letter A and four digits, such as A2848, or a model identifier such as iPhone15,2 or Mac16,1.", requestValueDialog: "What's the model number or identifier?")
	var query: String

	@MainActor
	func perform() async throws -> some IntentResult & ReturnsValue<[DeviceEntity]> & ProvidesDialog {
		let matches = DeviceIdentifier.matches(query, in: .bundled)
		let text = switch matches.count {
			case 0: "No device in the catalogue has the model number or identifier \(query)."
			case 1: "\(query) is the \(matches[0].name)."
			default: "\(query) matches \(matches.count) devices: \(matches.map(\.name).joined(separator: ", "))."
		}
		return .result(value: matches.map(DeviceEntity.init), dialog: IntentDialog(text: text))
	}
}

// MARK: Events

@available(iOS 27.3, macOS 27.3, *)
@AppIntent(.tool)
struct NextEventIntent: AppIntent {
	static let title: LocalizedStringResource = "Next Apple Event"
	static let description = IntentDescription("Says when Apple's next event is expected and what is expected there. Upcoming events haven't been announced by Apple.")

	@MainActor
	func perform() async throws -> some IntentResult & ReturnsValue<EventEntity> & ProvidesDialog {
		let catalogue = Catalogue.bundled
		guard let next = UpcomingTiming.coming(in: catalogue).first else {
			throw PomologyError("Pomology doesn't list any upcoming Apple events right now.")
		}
		var text = "The next Apple event is expected around \(CatalogueDates.title(next.date)): \(next.title). Apple hasn't announced this."
		if let products = next.products, !products.isEmpty {
			text += " Expected: " + products.map(\.name).joined(separator: ", ") + "."
		}
		return .result(value: EventEntity(next), dialog: IntentDialog(text: text))
	}
}

@available(iOS 27.3, macOS 27.3, *)
@AppIntent(.tool)
struct ExpectedProductsIntent: AppIntent {
	static let title: LocalizedStringResource = "Expected Products"
	static let description = IntentDescription("Lists the Apple products that are expected at upcoming events, optionally for one kind of device. These are rumours, not announced by Apple.")

	@Parameter(title: "Kind of Device", description: "Only list this kind of device, such as iPhone or Mac. Leave empty to list every kind.")
	var kind: DeviceKind?

	@MainActor
	func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
		var lines: [String] = []
		for event in UpcomingTiming.coming(in: .bundled) {
			let products = (event.products ?? []).filter { kind == nil || $0.category == kind?.rawValue }
			guard !products.isEmpty else { continue }
			lines.append("\(CatalogueDates.title(event.date)): " + products.map(\.name).joined(separator: ", "))
		}
		let subject = kind.map { "\($0.title) products" } ?? "products"
		let text = lines.isEmpty
			? "Pomology lists no expected \(subject) right now."
			: "Expected \(subject), not announced by Apple. " + lines.joined(separator: ". ") + "."
		return .result(value: text, dialog: IntentDialog(text: text))
	}
}

// MARK: Latest Beta

@available(iOS 27.3, macOS 27.3, *)
@AppIntent(.tool)
struct LatestBetaIntent: AppIntent {
	static let title: LocalizedStringResource = "Latest Beta"
	static let description = IntentDescription("Says the newest beta, release candidate or release of a version of an Apple operating system, with its build number and date.")

	@Parameter(title: "Operating System", description: "The system whose newest beta to find, such as iOS 27 or macOS 27.", requestValueDialog: "Which operating system?")
	var system: OperatingSystemEntity

	@MainActor
	func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
		let catalogue = Catalogue.bundled
		guard let os = catalogue.system(system.id) else { throw PomologyError("I couldn't find that system in the catalogue.") }
		let timelines = catalogue.betaTimelines(for: os)
		guard let timeline = timelines.first(where: { $0.builds.contains { !$0.isPredicted } }),
		      let build = timeline.builds.last(where: { !$0.isPredicted })
		else {
			let text = "Pomology has no betas listed for \(os.title)."
			return .result(value: text, dialog: IntentDialog(text: text))
		}
		var text = "The newest \(timeline.title) build is \(build.title)"
		if let number = build.build { text += ", build \(number)" }
		text += ", from \(build.dateText)."
		if build.stage == .release { text = "\(timeline.title) has been released, on \(build.dateText)." }
		if let upcoming = timeline.builds.first(where: \.isPredicted) {
			text += " The next build is expected around \(upcoming.dateText). Apple hasn't announced it."
		}
		if let source = timeline.source(for: build) { text += " Source: \(source.publisher)." }
		return .result(value: text, dialog: IntentDialog(text: text))
	}
}

// MARK: Watch Keynote

@available(iOS 27.3, macOS 27.3, *)
nonisolated enum WatchService: String, AppEnum, CaseIterable {
	case youtube, appleTV, podcasts

	static let typeDisplayRepresentation: TypeDisplayRepresentation = "Where to Watch"
	static let caseDisplayRepresentations: [WatchService: DisplayRepresentation] = [
		.youtube: "YouTube",
		.appleTV: "Apple TV",
		.podcasts: "Apple Podcasts",
	]

	var title: String {
		switch self {
			case .youtube: String(localized: "YouTube")
			case .appleTV: String(localized: "Apple TV")
			case .podcasts: String(localized: "Apple Podcasts")
		}
	}
}

@available(iOS 27.3, macOS 27.3, *)
@AppIntent(.tool)
struct WatchKeynoteIntent: AppIntent {
	static let title: LocalizedStringResource = "Watch Keynote"
	static let description = IntentDescription("Opens Apple's own recording of a past event on YouTube, Apple TV or Apple Podcasts.")

	@Parameter(title: "Event", description: "The past Apple event to watch, such as the September 2025 iPhone event.", requestValueDialog: "Which event?")
	var event: EventEntity

	@Parameter(title: "Service", description: "Where to watch: YouTube, Apple TV or Apple Podcasts. Leave empty to use whichever Apple has published.")
	var service: WatchService?

	@MainActor
	func perform() async throws -> some IntentResult & OpensIntent & ProvidesDialog {
		guard let past = Catalogue.bundled.event(event.id) else {
			throw PomologyError("\(event.title) hasn't happened yet, so there's nothing to watch.")
		}
		func link(_ service: WatchService) -> URL? {
			switch service {
				case .youtube: past.watch?.youtube
				case .appleTV: past.watch?.appleTV
				case .podcasts: past.watch?.podcasts
			}
		}
		let order: [WatchService] = [.youtube, .appleTV, .podcasts]
		if past.watch?.youtubeUnofficial != nil, order.allSatisfy({ link($0) == nil }) {
			throw PomologyError("Apple has no recording of \(past.title). Its page in Pomology links to an unofficial one.")
		}
		let chosen: WatchService
		if let service {
			guard link(service) != nil else {
				let others = order.filter { link($0) != nil }.map(\.title)
				throw PomologyError(others.isEmpty
					? "Pomology has no recording of \(past.title) on \(service.title) or anywhere else."
					: "Pomology has no \(service.title) link for \(past.title). It does have \(others.joined(separator: " and ")).")
			}
			chosen = service
		} else if let first = order.first(where: { link($0) != nil }) {
			chosen = first
		} else {
			throw PomologyError("Pomology has no recording of \(past.title).")
		}
		guard let url = link(chosen) else { throw PomologyError("Pomology has no recording of \(past.title).") }
		return .result(opensIntent: OpenURLIntent(url), dialog: IntentDialog(text: "Opening \(past.title) on \(chosen.title)."))
	}
}
