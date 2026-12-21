import SwiftUI

struct SortMenu: View {
	private static let options = [
		SpecComparator(rowID: "released", order: .reverse),
		SpecComparator(rowID: "released", order: .forward),
	]

	@Environment(Browser.self) private var browser
	@State private var checked: SpecComparator?

	var body: some View {
		Menu("Sort By", systemImage: "arrow.up.arrow.down") {
			MenuChoices<SpecComparator?>(options: Self.options, checked: checked, title: title) { comparator in
				if let comparator { browser.sortOrder = [comparator] }
			}
			.equatable()
		}
		.followingAfterMenuCloses(browser.sortOrder.first, into: $checked)
	}

	private func title(_ comparator: SpecComparator?) -> String {
		comparator?.order == .forward ? "Oldest First" : "Newest First"
	}
}
