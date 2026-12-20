import SwiftUI

struct SoftwareView: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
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
		.requiresCatalogue(["systems"], title: "Software")
		.toolbarTitleView("Software")
		.shareLinkToolbar(.software, title: "Software")
		.toolbar {
			ToolbarItem(placement: .primaryAction) {
				SoftwareFilterMenu()
			}
		}
	}

	@ViewBuilder private func sections(selectable: Bool) -> some View {
		let years = Dictionary(grouping: catalogue.systems.filter(browser.isShown)) { $0.year ?? 0 }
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

/// Picks which platforms the Software list shows. Only platforms the catalogue has are offered.
private struct SoftwareFilterMenu: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser

	var body: some View {
		@Bindable var browser = browser
		KindFilterMenu(
			heading: "Platform",
			kinds: OperatingSystem.Platform.allCases.filter { platform in catalogue.systems.contains { $0.platform == platform } },
			title: \.rawValue,
			selection: $browser.platforms
		)
	}
}
