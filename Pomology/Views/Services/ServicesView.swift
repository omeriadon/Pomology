import Defaults
import SwiftUI

/// Every one of Apple's subscriptions, by category. Tap one to open its plans.
struct ServicesView: View {
	@Environment(\.catalogue) private var catalogue
	@Default(.region) private var region

	var body: some View {
		let services = catalogue.services
		// The column for pictures is only there when something goes in it.
		let showsArt = services.contains(where: \.hasMark)
		List {
			ForEach(Service.Category.allCases) { category in
				let matching = services.filter { $0.category == category }
				if !matching.isEmpty {
					Section(category.title) {
						ForEach(matching) { service in
							RouteLink(route: .service(service.id)) {
								ServiceRow(service: service, region: region, showsArt: showsArt)
							}
						}
					}
				}
			}
		}
		.listStyle(.inset)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.overlay {
			if services.isEmpty {
				ContentUnavailableView("No Services Yet", systemImage: AppTab.servicesSymbol)
			}
		}
		.requiresCatalogue(["services"], title: String(localized: "Services"))
		.toolbarTitleView("Services")
		.shareCardToolbar(.services, title: String(localized: "Services")) {
			ServicesShareCard(services: services)
		}
	}
}

private struct ServiceRow: View {
	@Environment(\.replacesDetail) private var replacesDetail
	let service: Service
	let region: Region
	let showsArt: Bool

	var body: some View {
		CatalogueRow(
			title: service.name,
			lines: [service.tagline, service.startingPrice(in: region)],
			showsChevron: replacesDetail,
			roundsArt: false,
			showsArt: showsArt
		) { side in
			ServiceMark(icon: service.icon, symbol: service.symbol, size: side)
		}
	}
}
