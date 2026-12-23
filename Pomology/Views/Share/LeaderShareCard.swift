import SwiftUI

/// One of Apple's leaders: their portrait sitting on the bottom edge of the white, as on their page.
struct LeaderShareCard: View {
	let leader: Leader

	var body: some View {
		ShowcaseShareCard(title: leader.name) {
			ShareCardPicture(artwork: .asset(leader.portrait), fallback: Image(systemName: "person.fill"))
				.frame(maxHeight: .infinity, alignment: .bottom)
				.padding(.top, 16)
		} lines: {
			Text(leader.title)
				.foregroundStyle(.white)
				.lineLimit(2)
			Text(leader.subtitle ?? leader.group.title)
				.lineLimit(2)
		}
	}
}
