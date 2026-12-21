import SwiftUI

/// Switches the Collection screen between its lists.
struct CollectionSectionMenu: View {
	@Environment(Browser.self) private var browser

	var body: some View {
		@Bindable var browser = browser
		Menu {
			Picker("List", selection: $browser.collectionSection) {
				ForEach(CollectionSection.allCases) { section in
					Label(section.title, systemImage: section.symbol).tag(section)
				}
			}
		} label: {
			menuLabel
		}
	}

	private var menuLabel: some View {
		// Every name takes up room, unseen, so the menu keeps one width. A menu that changes width as it closes glitches.
		ZStack {
			ForEach(CollectionSection.allCases) { section in
				name(of: section).hidden()
			}
			name(of: browser.collectionSection)
		}
		.fixedSize()
	}

	/// Not a Label: the toolbar would drop the name.
	private func name(of section: CollectionSection) -> some View {
		HStack(spacing: 6) {
			Image(systemName: section.symbol)
			Text(section.title)
				.font(.headline)
		}
	}
}
