import SwiftData
import SwiftUI

struct SearchResultsSections: View {
	let results: SearchResults

	var body: some View {
		// Pages that matched by name go above everything, top results included.
		if leadsWithPages {
			pagesSection
		}
		topResultsSection
		ForEach(results.sectionOrder.dropFirst(leadsWithPages ? 1 : 0)) { section in
			sectionView(for: section)
		}
	}

	private var leadsWithPages: Bool {
		results.sectionOrder.first == .pages
	}

	@ViewBuilder private var pagesSection: some View {
		if !results.pages.isEmpty {
			Section("Pages") {
				ForEach(results.pages) { page in
					AppPageRow(page: page)
				}
			}
		}
	}

	@ViewBuilder private func sectionView(for section: SearchSection) -> some View {
		switch section {
			case .pages:
				pagesSection
			case .devices:
				devicesSection
			case .parts:
				if !results.parts.isEmpty {
					SearchPartsSection(parts: results.parts)
				}
			case .systems:
				systemsSection
			case .events:
				eventsSection
			case .betas:
				betasSection
			case .terms:
				termsSection
			case .services:
				servicesSection
		}
	}

	@ViewBuilder private var topResultsSection: some View {
		if results.showsTopResults {
			Section {
				ForEach(results.topResults) { hit in
					topResultRow(for: hit.item)
				}
			} header: {
				Text("Top Results")
			} footer: {
				Color.clear
					.frame(height: 8)
			}
		}
	}

	@ViewBuilder private func topResultRow(for item: TopSearchItem) -> some View {
		switch item {
			case let .page(page):
				AppPageRow(page: page)
			case let .device(device):
				HubDeviceRow(entry: DeviceEntry(variants: [device]))
			case let .part(part):
				SearchPartRow(part: part)
			case let .system(system):
				systemRow(system)
			case let .event(event):
				eventRow(event)
			case let .beta(timeline):
				betaRow(timeline)
			case let .term(term):
				termRow(term)
			case let .service(service):
				serviceRow(service)
		}
	}

	@ViewBuilder private var devicesSection: some View {
		if !results.devices.isEmpty {
			Section("Devices") {
				ForEach(results.devices) { device in
					HubDeviceRow(entry: DeviceEntry(variants: [device]))
				}
			}
		}
	}

	@ViewBuilder private var systemsSection: some View {
		if !results.systems.isEmpty {
			Section("Software") {
				ForEach(results.systems) { system in
					systemRow(system)
				}
			}
		}
	}

	@ViewBuilder private var eventsSection: some View {
		if !results.events.isEmpty {
			Section("Apple Events") {
				ForEach(results.events) { event in
					eventRow(event)
				}
			}
		}
	}

	@ViewBuilder private var betasSection: some View {
		if !results.betas.isEmpty {
			Section("Beta Timelines") {
				ForEach(results.betas) { timeline in
					betaRow(timeline)
				}
			}
		}
	}

	@ViewBuilder private var termsSection: some View {
		if !results.terms.isEmpty {
			Section("Glossary") {
				ForEach(results.terms) { term in
					termRow(term)
				}
			}
		}
	}

	@ViewBuilder private var servicesSection: some View {
		if !results.services.isEmpty {
			Section("Services") {
				ForEach(results.services) { service in
					serviceRow(service)
				}
			}
		}
	}

	private func serviceRow(_ service: Service) -> some View {
		RouteLink(route: .service(service.id)) {
			HubRow(title: service.name, detail: service.tagline, roundsArt: false) { side in
				ServiceMark(icon: service.icon, symbol: service.symbol, size: side)
			}
		}
	}

	private func systemRow(_ system: OperatingSystem) -> some View {
		RouteLink(route: .system(system.id)) {
			HubRow(title: system.title) { SystemIcon(system: system, size: $0) }
		}
	}

	private func eventRow(_ event: SearchEvent) -> some View {
		RouteLink(route: .event(event.id)) {
			HubRow(title: event.title, detail: event.dateText) { side in
				EventIcon(asset: event.iconAsset, size: side)
			}
		}
	}

	private func betaRow(_ timeline: BetaTimeline) -> some View {
		row(.betaTimeline(timeline.id), title: timeline.title) {
			Image(systemName: AppTab.betasSymbol)
		}
	}

	private func termRow(_ term: GlossaryTerm) -> some View {
		row(.glossaryTerm(term.id), title: term.term) {
			Image(systemName: "character.book.closed")
		}
	}

	private func row(_ route: Route, title: String, detail: String? = nil, @ViewBuilder art: @escaping () -> some View) -> some View {
		RouteLink(route: route) {
			HubRow(title: title, detail: detail) { _ in art() }
		}
	}
}

private struct SearchPartsSection: View {
	let parts: [Part]

	var body: some View {
		Section("Chips and Accessories") {
			ForEach(parts) { part in
				SearchPartRow(part: part)
			}
		}
	}
}

private struct SearchPartRow: View {
	let part: Part

	var body: some View {
		RouteLink(route: .part(part.id)) {
			HubRow(title: part.name, detail: part.type.title) { _ in
				if let asset = part.imageAsset {
					CatalogueImage(asset: asset, quality: .thumbnail) { part.type.icon }
						.scaledToFit()
				} else {
					part.type.icon
				}
			}
		}
	}
}

#if DEBUG
	/// Real results for one query, with the pages in them.
	private struct SearchPagesPreview: View {
		@State private var results = SearchResults()
		let query: String

		var body: some View {
			List {
				SearchResultsSections(results: results)
			}
			.task {
				let catalogue = Catalogue.bundled
				for await snapshot in GlobalSearch.stream(query: query, in: catalogue, pages: AppPage.all(in: catalogue), limit: 20) {
					results = snapshot
				}
			}
			.environment(Browser())
			.environment(SavedLibrary(context: PomologyStore.container.mainContext))
			.fontDesign(.monospaced)
		}
	}

	private struct TemporaryOrderDump: View {
		@State private var text = "searching"

		var body: some View {
			Text(text)
				.font(.system(size: 11, design: .monospaced))
				.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
				.task { await run() }
		}

		private func run() async {
			NSLog("PAGEDUMP started")
			text = "started"
			try? await Task.sleep(for: .seconds(1))
			let began = Date()
			let catalogue = Catalogue.bundled
			text = "catalogue " + String(Date().timeIntervalSince(began))
			try? await Task.sleep(for: .seconds(1))
			NSLog("PAGEDUMP catalogue loaded")
			let pages: [AppPage] = AppPage.all(in: catalogue)
			let queries: [String] = "settings,about,haptics,units,band fit,band,notifications,currency,my devices,iphone,iPhone 17,m4".components(separatedBy: ",")
			var lines: [String] = ["devices " + String(catalogue.devices.count) + " pages " + String(pages.count)]
			text = lines.joined()
			for query in queries + ["bandfit", "setings", "priv"] {
				var last = SearchResults()
				let start = Date()
				for await snapshot in GlobalSearch.stream(query: query, in: catalogue, pages: pages, limit: 20) {
					last = snapshot
					text = lines.joined(separator: "\n\n") + "\n\n" + line(query, last) + " @" + String(Date().timeIntervalSince(start))
				}
				lines.append(line(query, last))
				NSLog("PAGEDUMP %@ seconds=%f", line(query, last), Date().timeIntervalSince(start))
				text = lines.joined(separator: "\n\n")
			}
		}

		private func line(_ query: String, _ results: SearchResults) -> String {
			let order: String = results.sectionOrder.map(\.rawValue).joined(separator: ",")
			let pages: String = results.pages.map(\.title).joined(separator: "; ")
			let top: String = results.showsTopResults ? results.topResults.map(\.id).joined(separator: " ") : "-"
			return [query, order, pages, top].joined(separator: " | ")
		}
	}

	#Preview("Temporary dump", traits: .fixedLayout(width: 900, height: 900)) {
		TemporaryOrderDump()
	}

	#Preview("Phone, light", traits: .fixedLayout(width: 393, height: 750)) {
		SearchPagesPreview(query: "settings")
			.preferredColorScheme(.light)
	}

	#Preview("Phone, dark", traits: .fixedLayout(width: 393, height: 750)) {
		SearchPagesPreview(query: "notifications")
			.preferredColorScheme(.dark)
	}

	#Preview("Mac, light", traits: .fixedLayout(width: 1000, height: 700)) {
		SearchPagesPreview(query: "band")
			.preferredColorScheme(.light)
	}

	#Preview("Mac, dark", traits: .fixedLayout(width: 1000, height: 700)) {
		SearchPagesPreview(query: "band fit")
			.preferredColorScheme(.dark)
	}
#endif
