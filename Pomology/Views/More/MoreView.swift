import SwiftUI

/// The More section of the wide iPad sidebar: Events, Beta Timelines, the Glossary and Utilities, then Settings and About
/// in a section of their own. Narrow windows reach them from All, the Mac from its menu bar.
struct MoreView: View {
	var selection: Binding<Route?>

	var body: some View {
		PromptList(selection: selection) {
			#if DEBUG
				Section("Debug") {
					TuningPanelButton()
					ForEach(DebugScreen.allCases) { screen in
						Label(screen.title, systemImage: screen.symbol)
							.pickable(Route.debug(screen))
					}
				}
			#endif
			Section {
				Label { Text("Apple Events") } icon: { Image(custom: AppTab.eventsSymbol) }
					.pickable(Route.events)
				Label("Beta Timelines", systemImage: AppTab.betasSymbol)
					.pickable(Route.betas)
				Label("Glossary", systemImage: "character.book.closed")
					.pickable(Route.glossary)
				Label("Apple Leadership", systemImage: "person.3")
					.pickable(Route.leadership)
				Label("Services", systemImage: AppTab.servicesSymbol)
					.pickable(Route.services)
				if AppTab.wallpapers.isOffered {
					Label("Wallpapers", systemImage: "photo.on.rectangle.angled")
						.pickable(Route.wallpapers)
				}
				if AppTab.environments.isOffered {
					Label("Environments", systemImage: AppTab.environmentsSymbol)
						.pickable(Route.environments)
				}
				Label("Utilities", systemImage: "wrench.and.screwdriver")
					.pickable(Route.utilities)
			}
			// No title: these two are apart from the rest.
			Section {
				Label("Settings", systemImage: "gearshape")
					.pickable(Route.settings)
				Label("About", systemImage: "info.circle")
					.pickable(Route.about)
			}
		}
		.scrollContentBackground(.hidden)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.toolbarTitleView("More")
	}
}
