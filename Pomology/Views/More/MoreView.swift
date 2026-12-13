import SwiftUI

struct MoreView: View {
	var selection: Binding<Route?>?

	var body: some View {
		Group {
			if let selection {
				List(selection: selection) {
					Label("Settings", systemImage: "gearshape")
						.tag(Route.settings)
					Label("About", systemImage: "info.circle")
						.tag(Route.about)
				}
			} else {
				List {
					Section {
						NavigationLink {
							ChipsView()
						} label: {
							Label("Chips", systemImage: "cpu")
						}
						NavigationLink {
							AccessoriesView()
						} label: {
							Label("Accessories", systemImage: "puzzlepiece")
						}
					}
					Section {
						NavigationLink {
							SettingsView()
						} label: {
							Label("Settings", systemImage: "gearshape")
						}
						NavigationLink {
							AboutView()
						} label: {
							Label("About", systemImage: "info.circle")
						}
					}
				}
			}
		}
		.scrollContentBackground(.hidden)
		.listStyle(.inset)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.navigationTitle("More")
		.toolbarTitleDisplayMode(.inline)
	}
}
