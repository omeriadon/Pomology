import SwiftUI

/// The More tab on iPhone: links to a list for each kind of part, then settings and about. In wide windows
/// it's the sidebar's Settings and About.
struct MoreView: View {
	@Environment(\.catalogue) private var catalogue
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
					Section("Chips") {
						kindLinks(Part.Kind.chipKinds)
					}
					Section("Accessories") {
						kindLinks([.pencil, .keyboard, .accessory, .airtag, .display, .remote])
					}
					Section("Apple Watch Bands") {
						kindLink(.band)
					}
					Section("Settings and About") {
						NavigationLink(value: Route.settings) {
							Label("Settings", systemImage: "gearshape")
						}
						NavigationLink(value: Route.about) {
							Label("About", systemImage: "info.circle")
						}
					}
				}
			}
		}
		.scrollContentBackground(.hidden)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.toolbarTitleView("More")
	}

	/// A link to the list of one kind's parts. Kinds with no parts are left out.
	private func kindLinks(_ kinds: [Part.Kind]) -> some View {
		ForEach(kinds) { kind in
			if !catalogue.parts(kind).isEmpty {
				kindLink(kind)
			}
		}
	}

	private func kindLink(_ kind: Part.Kind) -> some View {
		NavigationLink(value: Route.kind(kind)) {
			LabeledContent {
				Text(catalogue.parts(kind).count, format: .number).monospaced()
			} label: {
				Label { Text(kind.title) } icon: { kind.icon }
			}
		}
	}
}
