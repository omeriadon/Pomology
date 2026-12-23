import SwiftUI

struct AccessoryCategoryView: View {
	@Environment(\.catalogue) private var catalogue
	let kind: Part.Kind
	var selection: Binding<Route?>?
	/// The kinds of input device to show. Empty shows them all.
	@State private var inputs: Set<Part.InputKind> = []
	/// The kinds of charger and cable to show. Empty shows them all.
	@State private var chargers: Set<Part.ChargerKind> = []

	var body: some View {
		let sections = catalogue.partSections(for: kind, inputs: inputs, chargers: chargers)
		let parts = sections.flatMap(\.parts)
		Group {
			if parts.isEmpty {
				ContentUnavailableView {
					Label { kind == .legacy ? Text("No Legacy Machines Yet") : Text("No \(kind.title) Yet") } icon: { kind.icon }
				} description: {
					kind == .legacy
						? Text("Legacy machines will show up here once they're added to the catalogue.")
						: Text("\(kind.title) will show up here once they're added to the catalogue.")
				}
			} else if kind == .band {
				BandListView(parts: parts, selection: selection)
			} else {
				Group {
					if let selection {
						PromptList(selection: selection) {
							rows(sections, selectable: true)
						}
					} else {
						List {
							rows(sections, selectable: false)
						}
					}
				}
				.scrollContentBackground(.hidden)
				.listStyle(.inset)
				.headersScroll()
				.scrollEdgeEffectStyle(.soft, for: .all)
			}
		}
		.requiresCatalogue([kind == .legacy ? "legacy" : "devices"], title: kind.title)
		.toolbarTitleView(kind.title)
		.toolbar {
			if kind.sidebarKind == .keyboard {
				ToolbarItem(placement: .primaryAction) {
					KindFilterMenu(heading: "Kind", kinds: Part.InputKind.allCases, title: \.title, selection: $inputs)
				}
			} else if kind == .charger {
				ToolbarItem(placement: .primaryAction) {
					KindFilterMenu(heading: "Kind", kinds: Part.ChargerKind.allCases, title: \.title, selection: $chargers)
				}
			}
		}
	}

	private func rows(_ sections: [PartSection], selectable: Bool) -> some View {
		ForEach(sections) { section in
			Section(section.title) {
				PartRows(parts: section.parts, selectable: selectable)
			}
		}
	}
}
