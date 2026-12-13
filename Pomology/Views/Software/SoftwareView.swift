import SwiftUI

struct SoftwareView: View {
	@Environment(\.catalogue) private var catalogue
	var selection: Binding<Route?>? = nil

	var body: some View {
		Group {
			if let selection {
				List(selection: selection) {
					sections(selectable: true)
				}
			} else {
				List {
					sections(selectable: false)
				}
			}
		}
		.scrollContentBackground(.hidden)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.listStyle(.inset)
		.navigationTitle("Software")
		.toolbarTitleDisplayMode(.inline)
	}

	@ViewBuilder private func sections(selectable: Bool) -> some View {
		let years = Dictionary(grouping: catalogue.systems) { $0.year ?? 0 }
		ForEach(years.keys.sorted(by: >), id: \.self) { year in
			Section {
				ForEach(years[year] ?? []) { system in
					let route = Route.system(system.id)
					let row = HStack(spacing: 14) {
						SystemIcon(system: system, size: 40)
						Text(system.title)
						Spacer(minLength: 0)
						let count = catalogue.devices(supporting: system).count
						if count > 0 {
							Text(count, format: .number)
								.monospaced()
								.foregroundStyle(.secondary)
								.accessibilityLabel("\(count) devices")
						}
					}
					.padding(.vertical, 2)
					if selectable {
						row.tag(route)
					} else {
						NavigationLink(value: route) { row }
					}
				}
			} header: {
				Text(String(year)).monospaced()
			}
		}
	}
}
