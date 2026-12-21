import SwiftUI

struct FilterMenu: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	let category: DeviceCategory

	private var families: [String] {
		category.orderedFamilies(Set(catalogue.devices(in: category).map(\.family)))
	}

	var body: some View {
		@Bindable var browser = browser
		KindFilterMenu(
			heading: "Family",
			kinds: families,
			title: { category.familyTitle($0) },
			selection: $browser.families
		)
	}
}
