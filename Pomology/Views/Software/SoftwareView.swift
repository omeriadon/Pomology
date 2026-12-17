import SwiftUI

struct SoftwareView: View {
	@Environment(\.catalogue) private var catalogue
	var selection: Binding<Route?>?

	var body: some View {
		Group {
			if let selection {
				PromptList(selection: selection) {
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
		.headersScroll()
		.contentMargins(.top, 0, for: .scrollContent)
		#if os(iOS)
			.toolbarVisibility(.hidden, for: .navigationBar)
		#endif
	}

	@ViewBuilder private func sections(selectable: Bool) -> some View {
		let years = Dictionary(grouping: catalogue.systems) { $0.year ?? 0 }
		let sortedYears = years.keys.sorted(by: >)
		ForEach(sortedYears, id: \.self) { year in
			Section {
				ForEach(years[year] ?? []) { system in
					let route = Route.system(system.id)
					let row = CatalogueRow(title: system.title) { side in
						SystemIcon(system: system, size: side)
					}
					if selectable {
						row.pickable(route)
					} else {
						NavigationLink(value: route) { row }
					}
				}
			} header: {
				Text(String(year)).monospaced()
			}
			#if os(iOS)
			.listSectionMargins(.top, year == sortedYears.first ? 0 : nil)
			#endif
		}
	}
}
