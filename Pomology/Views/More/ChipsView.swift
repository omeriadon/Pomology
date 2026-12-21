import SwiftUI

/// One section per kind of part, headed by its title, with the parts underneath. Kinds with no parts are left out.
func partSections(_ kinds: [Part.Kind], in catalogue: Catalogue, selectable: Bool) -> some View {
	ForEach(kinds) { kind in
		let parts = catalogue.parts(kind)
		if !parts.isEmpty {
			Section(kind.title) {
				PartRows(parts: parts, selectable: selectable)
			}
		}
	}
}

/// The chips, one section each. The chips column in a wide window, and the Chips tab in a narrow one.
struct ChipsView: View {
	var selection: Binding<Route?>?

	var body: some View {
		ChipSectionsList(selection: selection)
			.scrollContentBackground(.hidden)
			.listStyle(.inset)
			.requiresCatalogue(["components"], title: "Chips and Components")
			.toolbarTitleView("Chips")
			.toolbar {
				ToolbarItem(placement: .primaryAction) {
					ChipFilterMenu()
				}
			}
	}
}

private struct ChipSectionsList: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	let selection: Binding<Route?>?

	var body: some View {
		let kinds = browser.visibleChipKinds
		if let selection {
			PromptList(selection: selection) {
				partSections(kinds, in: catalogue, selectable: true)
			}
		} else {
			List {
				partSections(kinds, in: catalogue, selectable: false)
			}
		}
	}
}

/// Picks which classes of chip the Chips list shows. Only classes the catalogue has are offered.
private struct ChipFilterMenu: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser

	var body: some View {
		@Bindable var browser = browser
		KindFilterMenu(
			heading: "Kind",
			kinds: Part.Kind.chipKinds.filter { !catalogue.parts($0).isEmpty },
			title: \.title,
			selection: $browser.chipKinds
		)
	}
}
