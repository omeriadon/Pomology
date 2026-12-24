import Foundation

/// Lightweight, `Sendable` event representation for off-main-thread global search results.
nonisolated struct SearchEvent: Identifiable, Hashable, Sendable {
	let id: String
	let title: String
	let dateText: String
	let iconAsset: String?

	init(_ event: PastEvent) {
		id = event.id
		title = event.title
		let day = CatalogueDates.title(event.day)
		dateText = [event.name?.value.string, day].compactMap(\.self).joined(separator: " · ")
		iconAsset = event.icon?.asset
	}

	init(_ event: ConfirmedEvent) {
		id = event.id
		title = event.title
		let day = CatalogueDates.title(event.day)
		dateText = [event.name?.value.string, day].compactMap(\.self).joined(separator: " · ")
		iconAsset = event.icon?.asset
	}

	init(_ event: UpcomingEvent) {
		id = event.id
		title = event.title
		dateText = CatalogueDates.title(event.date)
		iconAsset = nil
	}
}

/// The typed sections in global search, ordered dynamically by relevance (continuous h-index).
nonisolated enum SearchSection: String, CaseIterable, Identifiable, Hashable, Sendable {
	case pages, devices, parts, systems, events, betas, terms, services

	var id: Self { self }
}

/// One item in the top-results section when many sections match.
nonisolated enum TopSearchItem: Hashable, Sendable {
	case page(AppPage)
	case device(Device)
	case part(Part)
	case system(OperatingSystem)
	case event(SearchEvent)
	case beta(BetaTimeline)
	case term(GlossaryTerm)
	case service(Service)

	var id: String {
		switch self {
			case let .page(page): "top.page.\(page.id)"
			case let .device(device): "top.device.\(device.id)"
			case let .part(part): "top.part.\(part.id)"
			case let .system(system): "top.system.\(system.id)"
			case let .event(event): "top.event.\(event.id)"
			case let .beta(timeline): "top.beta.\(timeline.id)"
			case let .term(term): "top.term.\(term.id)"
			case let .service(service): "top.service.\(service.id)"
		}
	}
}

nonisolated struct TopSearchResult: Identifiable, Hashable, Sendable {
	let item: TopSearchItem
	let score: Double

	var id: String { item.id }
}

nonisolated struct SearchResults: Hashable, Sendable {
	/// Minimum number of populated type sections required before showing the top-results section.
	static let topResultsMinSections = 3
	/// Minimum combined results across sections required before showing the top-results section.
	static let topResultsMinTotal = 15
	/// Maximum items shown in the top-results section.
	static let topResultsLimit = 5
	/// Enough places in the app to find one, without a short query filling the screen with them.
	static let pagesLimit = 8

	var pages: [AppPage] = []
	var devices: [Device] = []
	var parts: [Part] = []
	var systems: [OperatingSystem] = []
	var events: [SearchEvent] = []
	var betas: [BetaTimeline] = []
	var terms: [GlossaryTerm] = []
	var services: [Service] = []
	var topResults: [TopSearchResult] = []
	/// Populated sections ordered by relevance (highest first) using a continuous h-index.
	var sectionOrder: [SearchSection] = []

	var isEmpty: Bool {
		pages.isEmpty && devices.isEmpty && parts.isEmpty && systems.isEmpty && events.isEmpty && betas.isEmpty && terms.isEmpty && services.isEmpty
	}

	var populatedSectionCount: Int {
		[
			!pages.isEmpty,
			!devices.isEmpty,
			!parts.isEmpty,
			!systems.isEmpty,
			!events.isEmpty,
			!betas.isEmpty,
			!terms.isEmpty,
			!services.isEmpty,
		].count(where: { $0 })
	}

	var totalCount: Int {
		pages.count + devices.count + parts.count + systems.count + events.count + betas.count + terms.count + services.count
	}

	var showsTopResults: Bool {
		populatedSectionCount >= Self.topResultsMinSections && totalCount >= Self.topResultsMinTotal && !topResults.isEmpty
	}
}

/// Progressive, multi-batch fuzzy search across every catalogue type, running off the main thread.
///
/// Fields are scored in three waves (primary identity → secondary specs & summaries → deep text & smart relations),
/// accumulating per-token best scores across waves so multi-word cross-field queries work and results animate in smoothly.
nonisolated enum GlobalSearch {
	private struct Field {
		let value: String
		let weight: Double
		var kind: FuzzyTextSearch.FieldKind = .structured
	}

	/// Tracks the highest score each query token has achieved for a single item across batches.
	private struct ItemProgress {
		var tokenScores: [Double?]
		var fullScore: Double?
		var collapsedFullScore: Double?
		var relationalScore: Double?

		init(tokenCount: Int) {
			tokenScores = Array(repeating: nil, count: tokenCount)
		}

		mutating func absorb(
			fields: [Field],
			plan: FuzzyTextSearch.PreparedQuery,
			buffers: inout FuzzyTextSearch.Buffers
		) {
			for field in fields where !field.value.isEmpty {
				for (index, token) in plan.tokens.enumerated() {
					if let rawScore = token.score(in: field.value, kind: field.kind, buffers: &buffers) {
						let weighted = rawScore * field.weight
						if tokenScores[index].map({ weighted > $0 }) ?? true {
							tokenScores[index] = weighted
						}
					}
				}
				if let fullQuery = plan.fullQuery,
				   let rawScore = fullQuery.score(in: field.value, kind: field.kind, buffers: &buffers)
				{
					let weighted = rawScore * field.weight
					if fullScore.map({ weighted > $0 }) ?? true {
						fullScore = weighted
					}
				}
				if field.kind == .structured,
				   let collapsed = plan.collapsedFullQuery,
				   let rawScore = collapsed.score(in: field.value, kind: .structured, buffers: &buffers)
				{
					let weighted = rawScore * field.weight
					if collapsedFullScore.map({ weighted > $0 }) ?? true {
						collapsedFullScore = weighted
					}
				}
			}
		}

		mutating func boostRelational(_ score: Double) {
			if relationalScore.map({ score > $0 }) ?? true {
				relationalScore = score
			}
		}

		var finalScore: Double? {
			var direct: Double?
			var total = 0.0
			var allMatched = true
			for score in tokenScores {
				if let score {
					total += score
				} else {
					allMatched = false
					break
				}
			}
			if allMatched, !tokenScores.isEmpty {
				let average = total / Double(tokenScores.count)
				direct = fullScore.map { max(average, $0) } ?? average
			}
			if let collapsedFullScore {
				direct = direct.map { max($0, collapsedFullScore) } ?? collapsedFullScore
			}
			switch (direct, relationalScore) {
				case let (d?, r?): return max(d, r)
				case let (d?, nil): return d
				case let (nil, r?): return r
				case (nil, nil): return nil
			}
		}
	}

	private enum EventSource {
		case past(PastEvent)
		case confirmed(ConfirmedEvent)
		case upcoming(UpcomingEvent)

		var searchEvent: SearchEvent {
			switch self {
				case let .past(event): SearchEvent(event)
				case let .confirmed(event): SearchEvent(event)
				case let .upcoming(event): SearchEvent(event)
			}
		}

		var id: String {
			switch self {
				case let .past(event): event.id
				case let .confirmed(event): event.id
				case let .upcoming(event): event.id
			}
		}
	}

	/// How well a page in the app matched, which decides where the pages go.
	private enum PageMatch: Int, Comparable {
		/// Part of a title or keyword, or a near miss. The pages go after everything from the catalogue.
		case loose
		/// A whole keyword. The pages are ordered by relevance like any other section.
		case keyword
		/// The title, or nearly all of it. The pages go above everything.
		case title

		static func < (left: Self, right: Self) -> Bool { left.rawValue < right.rawValue }

		init(_ page: AppPage, query: String) {
			func plain(_ text: String) -> String {
				text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).filter { !$0.isWhitespace }
			}
			let query = plain(query)
			let title = plain(page.title)
			if page.canLead, query == title || (query.count >= 4 && title.hasPrefix(query) && query.count * 10 >= title.count * 7) {
				self = .title
			} else if page.canLead, page.keywords.contains(where: { plain($0) == query }) {
				self = .keyword
			} else {
				self = .loose
			}
		}
	}

	private static func pageFields(_ page: AppPage) -> [Field] {
		[Field(value: page.title, weight: 1.0)] + page.keywords.map { Field(value: $0, weight: 0.8) }
	}

	/// Whether a page is worth scoring. Typos are only forgiven in long words, as a short one is a letter away from too
	/// many others, so that "band" would find "Prices and Dates".
	private static func couldMatch(_ page: AppPage, _ plan: FuzzyTextSearch.PreparedQuery) -> Bool {
		let words = ([page.title] + page.keywords)
			.flatMap { $0.split { !$0.isLetter && !$0.isNumber } }
			.map { $0.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) }
		return plan.tokens.allSatisfy { token in
			token.raw.count >= 6 || words.contains { $0.hasPrefix(token.folded) }
		}
	}

	/// Streams progressive search snapshots off the main thread:
	/// 1. Primary identity fields (names, titles, years, model numbers, build numbers, terms)
	/// 2. Secondary specs, finishes, summaries, linked devices/systems, glossary definitions
	/// 3. Deep text (`whatChanged`, `notes`, Wikipedia excerpts, remaining specs) and smart relational matches
	static func stream(query: String, in catalogue: Catalogue, pages: [AppPage], limit: Int) -> AsyncStream<SearchResults> {
		AsyncStream { continuation in
			let worker = Task.detached(priority: .userInitiated) {
				guard let plan = FuzzyTextSearch.PreparedQuery(query) else {
					continuation.yield(SearchResults())
					continuation.finish()
					return
				}

				var buffers = FuzzyTextSearch.Buffers()

				let devices = catalogue.devices
				let parts = catalogue.parts(in: Part.Kind.allCases)
				let systems = catalogue.systems
				let eventSources: [EventSource] =
					catalogue.confirmedEvents.map { .confirmed($0) }
						+ catalogue.events.map { .past($0) }
						+ catalogue.upcomingEvents.map { .upcoming($0) }
				let betas = catalogue.betaTimelines
				let terms = catalogue.glossary.flatMap(\.terms)
				let services = catalogue.services

				let tokenCount = plan.tokens.count
				var deviceProgress = devices.map { _ in ItemProgress(tokenCount: tokenCount) }
				var partProgress = parts.map { _ in ItemProgress(tokenCount: tokenCount) }
				var systemProgress = systems.map { _ in ItemProgress(tokenCount: tokenCount) }
				var eventProgress = eventSources.map { _ in ItemProgress(tokenCount: tokenCount) }
				var betaProgress = betas.map { _ in ItemProgress(tokenCount: tokenCount) }
				var termProgress = terms.map { _ in ItemProgress(tokenCount: tokenCount) }
				var serviceProgress = services.map { _ in ItemProgress(tokenCount: tokenCount) }

				// Places in the app are only matched by their names and keywords, so they're done in one go. A single
				// letter would match too many of them.
				let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
				let rankedPages: [(page: AppPage, match: PageMatch, score: Double)] = trimmed.count < 2 ? [] : pages
					.compactMap { page in
						guard couldMatch(page, plan) else { return nil }
						var progress = ItemProgress(tokenCount: tokenCount)
						progress.absorb(fields: pageFields(page), plan: plan, buffers: &buffers)
						return progress.finalScore.map { (page, PageMatch(page, query: trimmed), $0) }
					}
					.sorted { ($0.match, $0.score) > ($1.match, $1.score) }

				var lastSnapshot: SearchResults?

				func emitIfChanged() {
					let snapshot = buildSnapshot(
						pages: rankedPages,
						devices: devices, deviceProgress: deviceProgress,
						parts: parts, partProgress: partProgress,
						systems: systems, systemProgress: systemProgress,
						events: eventSources, eventProgress: eventProgress,
						betas: betas, betaProgress: betaProgress,
						terms: terms, termProgress: termProgress,
						services: services, serviceProgress: serviceProgress,
						limit: limit
					)
					if snapshot != lastSnapshot {
						lastSnapshot = snapshot
						continuation.yield(snapshot)
					}
				}

				// MARK: Pass 1 — Primary identity fields

				for index in devices.indices {
					if Task.isCancelled { continuation.finish(); return }
					deviceProgress[index].absorb(fields: devicePrimaryFields(devices[index]), plan: plan, buffers: &buffers)
				}
				for index in parts.indices {
					if Task.isCancelled { continuation.finish(); return }
					partProgress[index].absorb(fields: partPrimaryFields(parts[index]), plan: plan, buffers: &buffers)
				}
				for index in systems.indices {
					if Task.isCancelled { continuation.finish(); return }
					systemProgress[index].absorb(fields: systemPrimaryFields(systems[index]), plan: plan, buffers: &buffers)
				}
				for index in eventSources.indices {
					if Task.isCancelled { continuation.finish(); return }
					eventProgress[index].absorb(fields: eventPrimaryFields(eventSources[index]), plan: plan, buffers: &buffers)
				}
				for index in betas.indices {
					if Task.isCancelled { continuation.finish(); return }
					betaProgress[index].absorb(fields: betaPrimaryFields(betas[index]), plan: plan, buffers: &buffers)
				}
				for index in terms.indices {
					if Task.isCancelled { continuation.finish(); return }
					termProgress[index].absorb(fields: termPrimaryFields(terms[index]), plan: plan, buffers: &buffers)
				}
				for index in services.indices {
					if Task.isCancelled { continuation.finish(); return }
					serviceProgress[index].absorb(fields: servicePrimaryFields(services[index]), plan: plan, buffers: &buffers)
				}

				emitIfChanged()
				await Task.yield()
				if Task.isCancelled { continuation.finish(); return }

				// MARK: Pass 2 — Secondary specs, finishes, summaries & linked names

				for index in devices.indices {
					if Task.isCancelled { continuation.finish(); return }
					deviceProgress[index].absorb(fields: deviceSecondaryFields(devices[index], in: catalogue), plan: plan, buffers: &buffers)
				}
				for index in parts.indices {
					if Task.isCancelled { continuation.finish(); return }
					partProgress[index].absorb(fields: partSecondaryFields(parts[index], in: catalogue), plan: plan, buffers: &buffers)
				}
				for index in systems.indices {
					if Task.isCancelled { continuation.finish(); return }
					systemProgress[index].absorb(fields: systemSecondaryFields(systems[index]), plan: plan, buffers: &buffers)
				}
				for index in eventSources.indices {
					if Task.isCancelled { continuation.finish(); return }
					eventProgress[index].absorb(fields: eventSecondaryFields(eventSources[index], in: catalogue), plan: plan, buffers: &buffers)
				}
				for index in betas.indices {
					if Task.isCancelled { continuation.finish(); return }
					betaProgress[index].absorb(fields: betaSecondaryFields(betas[index]), plan: plan, buffers: &buffers)
				}
				for index in terms.indices {
					if Task.isCancelled { continuation.finish(); return }
					termProgress[index].absorb(fields: termSecondaryFields(terms[index]), plan: plan, buffers: &buffers)
				}
				for index in services.indices {
					if Task.isCancelled { continuation.finish(); return }
					serviceProgress[index].absorb(fields: serviceSecondaryFields(services[index]), plan: plan, buffers: &buffers)
				}

				emitIfChanged()
				await Task.yield()
				if Task.isCancelled { continuation.finish(); return }

				// MARK: Pass 3 — Deep fields & smart relational expansion

				for index in devices.indices {
					if Task.isCancelled { continuation.finish(); return }
					deviceProgress[index].absorb(fields: deviceDeepFields(devices[index]), plan: plan, buffers: &buffers)
				}
				for index in parts.indices {
					if Task.isCancelled { continuation.finish(); return }
					partProgress[index].absorb(fields: partDeepFields(parts[index]), plan: plan, buffers: &buffers)
				}
				for index in eventSources.indices {
					if Task.isCancelled { continuation.finish(); return }
					eventProgress[index].absorb(fields: eventDeepFields(eventSources[index]), plan: plan, buffers: &buffers)
				}
				for index in betas.indices {
					if Task.isCancelled { continuation.finish(); return }
					betaProgress[index].absorb(fields: betaDeepFields(betas[index]), plan: plan, buffers: &buffers)
				}

				// Smart relational expansion (only for high-confidence primary/secondary matches):
				// - Strong part/chip matches surface every device that uses that part.
				// - Strong OS matches surface its beta timelines and launch devices.
				// - Strong past event matches surface the devices and systems announced there.
				let deviceIndexByID = Dictionary(uniqueKeysWithValues: devices.enumerated().map { ($1.id, $0) })
				let systemIndexByID = Dictionary(uniqueKeysWithValues: systems.enumerated().map { ($1.id, $0) })
				let betaIndexByID = Dictionary(uniqueKeysWithValues: betas.enumerated().map { ($1.id, $0) })

				for (index, part) in parts.enumerated() {
					guard let score = partProgress[index].finalScore, score >= 0.82 else { continue }
					for device in catalogue.devices(using: part) {
						if let deviceIndex = deviceIndexByID[device.id] {
							deviceProgress[deviceIndex].boostRelational(score * 0.74)
						}
					}
				}

				for (index, system) in systems.enumerated() {
					guard let score = systemProgress[index].finalScore, score >= 0.82 else { continue }
					for timeline in catalogue.betaTimelines(for: system) {
						if let betaIndex = betaIndexByID[timeline.id] {
							betaProgress[betaIndex].boostRelational(score * 0.72)
						}
					}
					for device in catalogue.devices(debutingWith: system) {
						if let deviceIndex = deviceIndexByID[device.id] {
							deviceProgress[deviceIndex].boostRelational(score * 0.64)
						}
					}
				}

				for (index, source) in eventSources.enumerated() {
					// Only expand an event's announced devices/systems when the query matched the event's own
					// Apple tagline/name (such as "WWDC26" or "Glowtime"), not when it only matched one product
					// listed alongside others in the event's title.
					guard case let .past(event) = source,
					      let tagline = event.name?.value.string,
					      let taglineScore = plan.score(fields: [tagline], kind: .structured, buffers: &buffers),
					      taglineScore >= 0.80,
					      let score = eventProgress[index].finalScore
					else { continue }
					for id in event.devices {
						if let deviceIndex = deviceIndexByID[id] {
							deviceProgress[deviceIndex].boostRelational(score * 0.68)
						}
					}
					for id in event.systems {
						if let systemIndex = systemIndexByID[id] {
							systemProgress[systemIndex].boostRelational(score * 0.68)
						}
					}
				}

				let finalSnapshot = buildSnapshot(
					pages: rankedPages,
					devices: devices, deviceProgress: deviceProgress,
					parts: parts, partProgress: partProgress,
					systems: systems, systemProgress: systemProgress,
					events: eventSources, eventProgress: eventProgress,
					betas: betas, betaProgress: betaProgress,
					terms: terms, termProgress: termProgress,
					services: services, serviceProgress: serviceProgress,
					limit: limit
				)
				if finalSnapshot != lastSnapshot {
					continuation.yield(finalSnapshot)
				}
				continuation.finish()
			}

			continuation.onTermination = { _ in
				worker.cancel()
			}
		}
	}

	// MARK: - Snapshot Assembly

	private static func buildSnapshot(
		pages: [(page: AppPage, match: PageMatch, score: Double)],
		devices: [Device], deviceProgress: [ItemProgress],
		parts: [Part], partProgress: [ItemProgress],
		systems: [OperatingSystem], systemProgress: [ItemProgress],
		events: [EventSource], eventProgress: [ItemProgress],
		betas: [BetaTimeline], betaProgress: [ItemProgress],
		terms: [GlossaryTerm], termProgress: [ItemProgress],
		services: [Service], serviceProgress: [ItemProgress],
		limit: Int
	) -> SearchResults {
		func ranked<Item>(_ items: [Item], progress: [ItemProgress]) -> [(item: Item, score: Double)] {
			items.indices
				.compactMap { index -> (item: Item, score: Double)? in
					guard let score = progress[index].finalScore else { return nil }
					return (items[index], score)
				}
				.sorted { $0.score > $1.score }
		}

		let rankedDevices = Array(ranked(devices, progress: deviceProgress).prefix(limit))
		let rankedParts = Array(ranked(parts, progress: partProgress).prefix(limit))
		let rankedSystems = Array(ranked(systems, progress: systemProgress).prefix(limit))
		let rankedEvents = Array(ranked(events, progress: eventProgress).prefix(limit))
		let rankedBetas = Array(ranked(betas, progress: betaProgress).prefix(limit))
		let rankedTerms = Array(ranked(terms, progress: termProgress).prefix(limit))
		let rankedServices = Array(ranked(services, progress: serviceProgress).prefix(limit))

		let sectionScores: [(section: SearchSection, relevance: Double)] = [
			(.devices, sectionRelevance(scores: rankedDevices.map(\.score))),
			(.parts, sectionRelevance(scores: rankedParts.map(\.score))),
			(.systems, sectionRelevance(scores: rankedSystems.map(\.score))),
			(.events, sectionRelevance(scores: rankedEvents.map(\.score))),
			(.betas, sectionRelevance(scores: rankedBetas.map(\.score))),
			(.terms, sectionRelevance(scores: rankedTerms.map(\.score))),
			(.services, sectionRelevance(scores: rankedServices.map(\.score))),
		]
		var sectionOrder = sectionScores
			.filter { $0.relevance > 0 }
			.sorted { $0.relevance > $1.relevance }
			.map(\.section)

		let shownPages = pages.prefix(min(SearchResults.pagesLimit, limit))
		if let best = shownPages.first {
			let index = switch best.match {
				case .title: 0
				case .keyword: sectionScores.filter { $0.relevance > sectionRelevance(scores: shownPages.map(\.score)) }.count
				case .loose: sectionOrder.count
			}
			sectionOrder.insert(.pages, at: index)
		}

		var result = SearchResults(
			pages: shownPages.map(\.page),
			devices: rankedDevices.map(\.item),
			parts: rankedParts.map(\.item),
			systems: rankedSystems.map(\.item),
			events: rankedEvents.map(\.item.searchEvent),
			betas: rankedBetas.map(\.item),
			terms: rankedTerms.map(\.item),
			services: rankedServices.map(\.item),
			topResults: [],
			sectionOrder: sectionOrder
		)

		if result.populatedSectionCount >= SearchResults.topResultsMinSections,
		   result.totalCount >= SearchResults.topResultsMinTotal
		{
			var candidates: [TopSearchResult] = []
			// Pages already at the top aren't listed twice, and loose matches don't take a catalogue result's place.
			if sectionOrder.first != .pages {
				candidates.append(contentsOf: shownPages.filter { $0.match == .keyword }.map {
					TopSearchResult(item: .page($0.page), score: $0.score)
				})
			}
			candidates.append(contentsOf: rankedDevices.prefix(SearchResults.topResultsLimit).map {
				TopSearchResult(item: .device($0.item), score: $0.score)
			})
			candidates.append(contentsOf: rankedParts.prefix(SearchResults.topResultsLimit).map {
				TopSearchResult(item: .part($0.item), score: $0.score)
			})
			candidates.append(contentsOf: rankedSystems.prefix(SearchResults.topResultsLimit).map {
				TopSearchResult(item: .system($0.item), score: $0.score)
			})
			candidates.append(contentsOf: rankedEvents.prefix(SearchResults.topResultsLimit).map {
				TopSearchResult(item: .event($0.item.searchEvent), score: $0.score)
			})
			candidates.append(contentsOf: rankedBetas.prefix(SearchResults.topResultsLimit).map {
				TopSearchResult(item: .beta($0.item), score: $0.score)
			})
			candidates.append(contentsOf: rankedTerms.prefix(SearchResults.topResultsLimit).map {
				TopSearchResult(item: .term($0.item), score: $0.score)
			})
			candidates.append(contentsOf: rankedServices.prefix(SearchResults.topResultsLimit).map {
				TopSearchResult(item: .service($0.item), score: $0.score)
			})
			result.topResults = Array(
				candidates
					.sorted { $0.score > $1.score }
					.prefix(SearchResults.topResultsLimit)
			)
		}

		return result
	}

	/// Continuous h-index over a section's sorted descending scores:
	/// `max_{k=1..n} (score_k * (1 + 0.05 * ln(k)))`.
	/// Low-scoring tail items never drag down a section's relevance, while several strong
	/// matches outrank a section with only weak or incidental hits.
	private static func sectionRelevance(scores: [Double]) -> Double {
		var best = 0.0
		for (index, score) in scores.enumerated() {
			let rank = Double(index + 1)
			let value = score * (1.0 + 0.05 * log(rank))
			if value > best { best = value }
		}
		return best
	}

	// MARK: - Device Fields

	private static func devicePrimaryFields(_ device: Device) -> [Field] {
		var fields: [Field] = [Field(value: device.name, weight: 1.0)]

		if let group = device.variantGroup {
			fields.append(Field(value: group.name, weight: 0.98))
			fields.append(Field(value: group.label, weight: 0.94))
		}
		if let category = device.deviceCategory {
			let familyTitle = category.familyTitle(device.family)
			fields.append(Field(value: familyTitle, weight: 0.95))
			if category.title != familyTitle {
				fields.append(Field(value: category.title, weight: 0.92))
			}
		} else {
			fields.append(Field(value: device.family, weight: 0.95))
		}
		if let year = device.year {
			fields.append(Field(value: String(year), weight: 0.9))
		}
		for model in device.specs["modelNumbers"]?.value.strings ?? [] {
			fields.append(Field(value: model, weight: 0.92))
		}
		for chargingCase in device.chargingCases ?? [] {
			for model in chargingCase.specs["chargingCaseModelNumbers"]?.value.strings ?? [] {
				fields.append(Field(value: model, weight: 0.9))
			}
		}
		for identifier in device.specs["modelIdentifier"]?.value.strings ?? [] {
			fields.append(Field(value: identifier, weight: 0.92))
		}

		return fields
	}

	/// Secondary hardware specs on a device. `launchOS` and `latestOS` are intentionally excluded here so
	/// searching e.g. "18 pro max" doesn't match older Pro Max phones via "iOS 18".
	private static let deviceSecondarySpecKeys: Set<String> = [
		"chip", "coProcessor", "modem", "wireless", "ultraWideband",
		"port", "connector", "biometrics",
		"material", "frameMaterial", "backMaterial", "waterResistance",
		"cellular", "wifi", "bluetooth", "charging", "formFactor",
	]

	private static let deviceExcludedDeepSpecKeys: Set<String> = [
		"modelNumbers", "modelIdentifier", "launchOS", "latestOS", "released", "discontinued",
	]

	private static func deviceSecondaryFields(_ device: Device, in catalogue: Catalogue) -> [Field] {
		var fields: [Field] = []

		if let chipName = device.chipID.flatMap({ catalogue.parts[$0]?.name }) {
			fields.append(Field(value: chipName, weight: 0.92))
		}
		if let coProcessorID = device.specs["coProcessor"]?.value.string,
		   let coProcessorName = catalogue.parts[coProcessorID]?.name
		{
			fields.append(Field(value: coProcessorName, weight: 0.9))
		}
		for finish in device.finishes {
			fields.append(Field(value: finish.name, weight: 0.82))
		}
		for key in deviceSecondarySpecKeys {
			guard let spec = device.specs[key] else { continue }
			for text in resolvedSpecTexts(spec, in: catalogue) {
				fields.append(Field(value: text, weight: 0.78))
			}
		}
		for screen in device.screens {
			if let tech = screen.specs["displayTechnology"]?.value.string {
				fields.append(Field(value: tech, weight: 0.78))
			}
			if let cutout = screen.specs["cutout"]?.value.string {
				fields.append(Field(value: cutout, weight: 0.76))
			}
		}

		return fields
	}

	private static func deviceDeepFields(_ device: Device) -> [Field] {
		var fields: [Field] = []

		for change in device.whatChanged {
			fields.append(Field(value: change.text, weight: 0.68, kind: .prose))
		}
		if let notes = device.notes {
			fields.append(Field(value: notes, weight: 0.68, kind: .prose))
		}
		for (key, spec) in device.specs
			where !deviceSecondarySpecKeys.contains(key) && !deviceExcludedDeepSpecKeys.contains(key)
		{
			for text in rawSpecTexts(spec) {
				fields.append(Field(value: text, weight: 0.66, kind: .prose))
			}
		}
		for group in device.screens + device.cameras + (device.configurations ?? []) + (device.cases ?? []) + (device.chargingCases ?? []) {
			fields.append(Field(value: group.name, weight: 0.68, kind: .prose))
			for spec in group.specs.values {
				for text in rawSpecTexts(spec) {
					fields.append(Field(value: text, weight: 0.64, kind: .prose))
				}
			}
		}

		return fields
	}

	// MARK: - Part Fields

	private static func partPrimaryFields(_ part: Part) -> [Field] {
		var fields: [Field] = [
			Field(value: part.name, weight: 1.0),
			Field(value: part.type.title, weight: 0.88),
		]
		if let year = part.year {
			fields.append(Field(value: String(year), weight: 0.85))
		}
		for model in part.specs["modelNumbers"]?.value.strings ?? [] {
			fields.append(Field(value: model, weight: 0.92))
		}
		return fields
	}

	private static func partSecondaryFields(_ part: Part, in catalogue: Catalogue) -> [Field] {
		var fields: [Field] = [Field(value: part.summary, weight: 0.82, kind: .prose)]

		for finish in part.finishes ?? [] {
			fields.append(Field(value: finish.name, weight: 0.8))
		}
		for variant in part.variants ?? [] {
			fields.append(Field(value: variant.name, weight: 0.84))
		}
		if let chart = part.chart {
			fields.append(Field(value: chart.maker.title, weight: 0.82))
			if let section = chart.section {
				fields.append(Field(value: section, weight: 0.8))
			}
			fields.append(Field(value: chart.description, weight: 0.76, kind: .prose))
			for band in chart.bands {
				fields.append(Field(value: band.name, weight: 0.78))
				if let subtitle = band.subtitle {
					fields.append(Field(value: subtitle, weight: 0.74))
				}
				for model in band.models ?? [] {
					fields.append(Field(value: model, weight: 0.86))
				}
			}
		}
		for (key, spec) in part.specs where key != "modelNumbers" && key != "productReleased" {
			for text in resolvedSpecTexts(spec, in: catalogue) {
				fields.append(Field(value: text, weight: 0.76))
			}
		}

		return fields
	}

	private static func partDeepFields(_ part: Part) -> [Field] {
		var fields: [Field] = []

		for variant in part.variants ?? [] {
			for spec in variant.specs.values {
				for text in rawSpecTexts(spec) {
					fields.append(Field(value: text, weight: 0.66, kind: .prose))
				}
			}
		}
		if let chart = part.chart {
			for note in chart.notes {
				fields.append(Field(value: note, weight: 0.64, kind: .prose))
			}
			for band in chart.bands {
				if let release = band.release {
					fields.append(Field(value: release, weight: 0.64))
				}
				if let desc = band.page?.description {
					fields.append(Field(value: desc, weight: 0.62, kind: .prose))
				}
				if let material = band.page?.material {
					fields.append(Field(value: material, weight: 0.66))
				}
			}
		}

		return fields
	}

	// MARK: - Operating System Fields

	private static func systemPrimaryFields(_ system: OperatingSystem) -> [Field] {
		var fields: [Field] = [
			Field(value: system.title, weight: 1.0),
			Field(value: system.brand, weight: 0.9),
			Field(value: system.platform.rawValue, weight: 0.9),
		]
		if let codename = system.name?.value.string {
			fields.append(Field(value: codename, weight: 0.96))
		}
		if let year = system.year {
			fields.append(Field(value: String(year), weight: 0.88))
		}
		return fields
	}

	private static func systemSecondaryFields(_ system: OperatingSystem) -> [Field] {
		var fields: [Field] = []
		if let introduced = system.introduced.value.string {
			fields.append(Field(value: CatalogueDates.title(introduced), weight: 0.78, kind: .prose))
		}
		if let released = system.released.value.string {
			fields.append(Field(value: CatalogueDates.title(released), weight: 0.78, kind: .prose))
		}
		return fields
	}

	// MARK: - Event Fields

	private static func eventPrimaryFields(_ source: EventSource) -> [Field] {
		switch source {
			case let .past(event):
				var fields: [Field] = [
					Field(value: event.title, weight: 1.0),
					Field(value: CatalogueDates.title(event.day), weight: 0.88, kind: .prose),
					Field(value: event.format.title, weight: 0.8),
				]
				if let tagline = event.name?.value.string {
					fields.append(Field(value: tagline, weight: 0.96))
				}
				return fields
			case let .confirmed(event):
				var fields: [Field] = [
					Field(value: event.title, weight: 1.0),
					Field(value: CatalogueDates.title(event.day), weight: 0.88, kind: .prose),
					Field(value: event.format.title, weight: 0.8),
				]
				if let tagline = event.name?.value.string {
					fields.append(Field(value: tagline, weight: 0.96))
				}
				return fields
			case let .upcoming(event):
				var fields: [Field] = [
					Field(value: event.title, weight: 1.0),
					Field(value: CatalogueDates.title(event.date), weight: 0.88, kind: .prose),
				]
				if let format = event.format {
					fields.append(Field(value: format.title, weight: 0.8))
				}
				return fields
		}
	}

	private static func eventSecondaryFields(_ source: EventSource, in catalogue: Catalogue) -> [Field] {
		var fields: [Field] = []
		switch source {
			case let .past(event):
				fields.append(Field(value: event.summary, weight: 0.8, kind: .prose))
				for id in event.devices {
					if let name = catalogue.device(id)?.name {
						fields.append(Field(value: name, weight: 0.82))
					}
				}
				for id in event.systems {
					if let title = catalogue.system(id)?.title {
						fields.append(Field(value: title, weight: 0.8))
					}
				}
				for highlight in event.highlights {
					fields.append(Field(value: highlight.title, weight: 0.8))
				}
			case let .confirmed(event):
				fields.append(Field(value: event.summary, weight: 0.8, kind: .prose))
				if let location = event.location {
					fields.append(Field(value: location, weight: 0.8))
				}
				for product in event.products ?? [] {
					fields.append(Field(value: product.name, weight: 0.8))
				}
				for highlight in event.highlights ?? [] {
					fields.append(Field(value: highlight.title, weight: 0.8))
				}
			case let .upcoming(event):
				if let summary = event.summary {
					fields.append(Field(value: summary, weight: 0.8, kind: .prose))
				}
				for product in event.products ?? [] {
					fields.append(Field(value: product.name, weight: 0.8))
				}
				for highlight in event.highlights ?? [] {
					fields.append(Field(value: highlight.title, weight: 0.8))
				}
		}
		return fields
	}

	private static func eventDeepFields(_ source: EventSource) -> [Field] {
		var fields: [Field] = []
		switch source {
			case let .past(event):
				for highlight in event.highlights {
					fields.append(Field(value: highlight.description, weight: 0.68, kind: .prose))
				}
			case let .confirmed(event):
				for highlight in event.highlights ?? [] {
					if let description = highlight.description {
						fields.append(Field(value: description, weight: 0.68, kind: .prose))
					}
				}
				for product in event.products ?? [] {
					if let note = product.note {
						fields.append(Field(value: note, weight: 0.66, kind: .prose))
					}
				}
				if let live = event.live {
					if let headline = live.headline {
						fields.append(Field(value: headline, weight: 0.72, kind: .prose))
					}
					if let status = live.status {
						fields.append(Field(value: status, weight: 0.68, kind: .prose))
					}
					for announcement in live.announcements ?? [] {
						fields.append(Field(value: announcement.title, weight: 0.72))
						if let detail = announcement.detail {
							fields.append(Field(value: detail, weight: 0.66, kind: .prose))
						}
					}
				}
			case let .upcoming(event):
				for highlight in event.highlights ?? [] {
					if let description = highlight.description {
						fields.append(Field(value: description, weight: 0.68, kind: .prose))
					}
				}
				for product in event.products ?? [] {
					if let note = product.note {
						fields.append(Field(value: note, weight: 0.66, kind: .prose))
					}
				}
		}
		return fields
	}

	// MARK: - Beta Timeline Fields

	private static func betaPrimaryFields(_ timeline: BetaTimeline) -> [Field] {
		var fields: [Field] = [
			Field(value: timeline.title, weight: 0.9),
			Field(value: "\(timeline.title) beta", weight: 1.0),
			Field(value: timeline.platform.rawValue, weight: 0.84),
			Field(value: timeline.version, weight: 0.86),
		]
		for build in timeline.builds {
			if let number = build.build {
				fields.append(Field(value: number, weight: 0.94))
			}
		}
		return fields
	}

	private static func betaSecondaryFields(_ timeline: BetaTimeline) -> [Field] {
		var fields: [Field] = []
		if let expected = timeline.expected {
			fields.append(Field(value: expected, weight: 0.8, kind: .prose))
		}
		for build in timeline.builds {
			fields.append(Field(value: build.title, weight: 0.76))
			fields.append(Field(value: build.dateText, weight: 0.76, kind: .prose))
			if let note = build.note {
				fields.append(Field(value: note, weight: 0.74, kind: .prose))
			}
			if let expected = build.expected {
				fields.append(Field(value: expected, weight: 0.74, kind: .prose))
			}
		}
		return fields
	}

	private static func betaDeepFields(_ timeline: BetaTimeline) -> [Field] {
		var fields: [Field] = []
		for build in timeline.builds {
			for change in build.changes ?? [] {
				fields.append(Field(value: change.text, weight: 0.68, kind: .prose))
			}
		}
		return fields
	}

	// MARK: - Glossary Fields

	private static func termPrimaryFields(_ term: GlossaryTerm) -> [Field] {
		var fields: [Field] = [Field(value: term.term, weight: 0.94)]
		if let aka = term.aka {
			fields.append(Field(value: aka, weight: 0.88))
		}
		return fields
	}

	private static func termSecondaryFields(_ term: GlossaryTerm) -> [Field] {
		[Field(value: term.definition, weight: 0.78, kind: .prose)]
	}

	// MARK: - Service Fields

	private static func servicePrimaryFields(_ service: Service) -> [Field] {
		[Field(value: service.name, weight: 0.96)] + service.plans.map { Field(value: "\(service.name) \($0.name)", weight: 0.85) }
	}

	private static func serviceSecondaryFields(_ service: Service) -> [Field] {
		[Field(value: service.tagline, weight: 0.8, kind: .prose), Field(value: service.summary, weight: 0.72, kind: .prose)]
			+ service.groups.flatMap(\.features).map { Field(value: $0.label, weight: 0.7) }
	}

	// MARK: - Spec Text Helpers

	private static func resolvedSpecTexts(_ spec: Spec, in catalogue: Catalogue) -> [String] {
		var texts: [String] = []
		for string in spec.value.strings where string != "none" {
			if let partName = catalogue.parts[string]?.name {
				texts.append(partName)
			} else {
				texts.append(string)
			}
		}
		if let note = spec.note {
			texts.append(note)
		}
		return texts
	}

	private static func rawSpecTexts(_ spec: Spec) -> [String] {
		var texts = spec.value.strings.filter { $0 != "none" }
		if let note = spec.note {
			texts.append(note)
		}
		return texts
	}
}
