import SwiftUI

struct DestinationView: View {
	@Environment(\.catalogue) private var catalogue
	let route: Route

	var body: some View {
		switch route {
			case let .device(id):
				deviceView(id)
			case let .part(id):
				partView(id)
			case let .band(family, colour):
				bandView(colour, in: family)
			case let .system(id):
				systemView(id)
			case .settings:
				SettingsView()
			case let .settingsPage(screen):
				settingsView(screen)
			case .about:
				AboutView()
			case .events:
				EventsView()
			case let .event(id):
				eventView(id)
			case .betas:
				BetasView()
			case let .betaTimeline(id):
				betaTimelineView(id)
			case .glossary:
				GlossaryView()
			case let .glossaryTerm(id):
				glossaryTermView(id)
			case .leadership:
				LeadershipView()
			case let .leader(id):
				leaderView(id)
			case .services:
				ServicesView()
			case let .service(id):
				serviceView(id)
			case .wallpapers:
				WallpapersView()
			case .environments:
				EnvironmentsView()
			case let .environment(id):
				environmentView(id)
			case .search:
				SearchView()
			case .utilities:
				UtilitiesView()
			case let .utility(kind):
				UtilityView(kind: kind)
			case let .kind(kind):
				AccessoryCategoryView(kind: kind)
			#if DEBUG
				case let .debug(screen):
					DebugDestinationView(screen: screen)
				case .debugList:
					DebugListView()
			#endif
		}
	}

	@ViewBuilder private func settingsView(_ screen: SettingsScreen) -> some View {
		switch screen {
			case .general: SettingsView()
			case .notifications: NotificationsSettingsView()
			case .downloads: CatalogueDownloadsView()
			case .lists: ListsSettingsView()
		}
	}

	@ViewBuilder private func deviceView(_ id: String) -> some View {
		if let device = catalogue.device(id) {
			DeviceView(device: device).showsDeviceForCommands(device)
		} else {
			missing
		}
	}

	@ViewBuilder private func partView(_ id: String) -> some View {
		if let part = catalogue.parts[id] { PartView(part: part) } else { missing }
	}

	@ViewBuilder private func bandView(_ colour: String, in family: String) -> some View {
		if let band = catalogue.band(colour, in: family) { BandDetail(band: band) } else { missing }
	}

	@ViewBuilder private func systemView(_ id: String) -> some View {
		if let system = catalogue.system(id) { SystemView(system: system) } else { missing }
	}

	@ViewBuilder private func eventView(_ id: String) -> some View {
		if let event = catalogue.event(id) {
			EventView(event: event)
		} else if let event = catalogue.confirmedEvent(id) {
			ConfirmedEventView(event: event)
		} else if let event = catalogue.upcomingEvent(id) {
			UpcomingEventView(event: event)
		} else {
			missing
		}
	}

	@ViewBuilder private func betaTimelineView(_ id: String) -> some View {
		if let timeline = catalogue.betaTimeline(id) { BetaTimelineView(timeline: timeline) } else { missing }
	}

	@ViewBuilder private func glossaryTermView(_ id: String) -> some View {
		if let term = catalogue.glossaryTerm(id) { GlossaryTermView(term: term) } else { missing }
	}

	@ViewBuilder private func leaderView(_ id: String) -> some View {
		if let leader = catalogue.leader(id) { LeaderView(leader: leader) } else { missing }
	}

	@ViewBuilder private func serviceView(_ id: String) -> some View {
		if let service = catalogue.service(id) { ServiceView(service: service) } else { missing }
	}

	@ViewBuilder private func environmentView(_ id: String) -> some View {
		if let environment = catalogue.environment(id) { EnvironmentView(environment: environment) } else { missing }
	}

	private var missing: some View {
		ContentUnavailableView("Not in the Catalogue", systemImage: "questionmark")
	}
}
