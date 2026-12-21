import SwiftUI

struct SoftwareView: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	var selection: Binding<Route?>?

	private var groupedSystems: [(year: Int, systems: [OperatingSystem])] {
		let years = Dictionary(grouping: catalogue.systems.filter(browser.isShown)) { $0.year ?? 0 }
		return years.keys.sorted(by: >).map { year in
			(year: year, systems: years[year] ?? [])
		}
	}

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
		.toolbar {
			ToolbarItem(placement: .primaryAction) {
				SoftwareFilterMenu()
			}
		}
	}

	@ViewBuilder private func sections(selectable: Bool) -> some View {
		let groups = groupedSystems
		ForEach(groups, id: \.year) { group in
			SoftwareYearSection(
				year: group.year,
				systems: group.systems,
				isFirst: group.year == groups.first?.year,
				selectable: selectable
			)
		}
	}
}

private struct SoftwareYearSection: View {
	let year: Int
	let systems: [OperatingSystem]
	let isFirst: Bool
	let selectable: Bool

	var body: some View {
		Section {
			ForEach(systems) { system in
				SoftwareSystemRow(system: system, selectable: selectable)
			}
		} header: {
			Text(String(year)).monospaced()
		}
		#if os(iOS)
		.listSectionMargins(.top, isFirst ? 0 : nil)
		#endif
	}
}

private struct SoftwareSystemRow: View {
	let system: OperatingSystem
	let selectable: Bool

	var body: some View {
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
