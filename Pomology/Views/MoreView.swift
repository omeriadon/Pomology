import SwiftUI

struct MoreView: View {
	var selection: Binding<Route?>? = nil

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

struct AboutView: View {
	@Environment(\.catalogue) private var catalogue

	var body: some View {
		Form {
			Section {
				VStack(alignment: .leading, spacing: 6) {
					Text("Pomology")
						.font(.title2.bold())
					Text("The study of apples. A native catalogue of Apple hardware.")
						.foregroundStyle(.secondary)
				}
				.padding(.vertical, 4)
				if let version {
					LabeledContent("Version") {
						Text(version).monospaced()
					}
				}
			}

			Section("Catalogue") {
				LabeledContent("Devices") { Text(catalogue.devices.count, format: .number).monospaced() }
				LabeledContent("Chips") { Text(catalogue.parts(in: Part.Kind.chipKinds).count, format: .number).monospaced() }
				LabeledContent("Accessories") { Text(catalogue.parts(in: Part.Kind.accessoryKinds).count, format: .number).monospaced() }
				LabeledContent("Operating Systems") { Text(catalogue.systems.count, format: .number).monospaced() }
			}

			Section("Notes") {
				Text("Every spec links back to the source it came from, and anything unknown says so.")
				Text("Pomology isn't affiliated with Apple.")
				Text("Wikipedia excerpts are used under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).")
			}
		}
		.formStyle(.grouped)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.navigationTitle("About")
		.toolbarTitleDisplayMode(.inline)
	}

	private var version: String? {
		let info = Bundle.main.infoDictionary
		guard let short = info?["CFBundleShortVersionString"] as? String else { return nil }
		if let build = info?["CFBundleVersion"] as? String {
			return "\(short) (\(build))"
		}
		return short
	}
}
