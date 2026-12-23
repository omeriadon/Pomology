import SwiftUI

/// A page's Share button: its picture card, or a `pomology://` link to it, so whoever opens it lands there.
struct ShareMenu: View {
	let link: DeepLink
	let title: String
	var help: LocalizedStringKey = "Share this page"
	let shareCard: () -> Void

	var body: some View {
		Menu {
			Button("Share Card", systemImage: "photo", action: shareCard)
			ShareLink(item: link.url) {
				Label("Share Link", systemImage: "square.and.arrow.up")
			}
			Button("Copy Link", systemImage: "link") {
				Pasteboard.copy(link.url)
			}
		} label: {
			Label("Share", systemImage: "square.and.arrow.up")
		}
		.help(help)
		.accessibilityLabel("Share \(title)")
	}
}

extension View {
	/// Adds a Share button to the toolbar, with a card that looks the same in light and dark.
	/// `artwork` is every picture the card draws.
	func shareCardToolbar(
		_ link: DeepLink,
		title: String,
		artwork: ShareCardArtwork? = nil,
		@ViewBuilder card: @escaping () -> some View
	) -> some View {
		modifier(ShareCardToolbarModifier(link: link, title: title, artwork: artwork, card: card))
	}
}

private struct ShareCardToolbarModifier<Card: View>: ViewModifier {
	@State private var isSharing = false
	let link: DeepLink
	let title: String
	let artwork: ShareCardArtwork?
	let card: () -> Card

	func body(content: Content) -> some View {
		content
			.toolbar {
				ToolbarItem(placement: .primaryAction) {
					ShareMenu(link: link, title: title) { isSharing = true }
				}
			}
			.sheet(isPresented: $isSharing) {
				ShareCardSheet(
					title: title,
					link: link,
					showsAppearance: false,
					artwork: { _ in [artwork].compactMap(\.self) }
				) { _, _ in
					card()
				}
				// A page can be reused for another item, which must never get this one's card.
				.id(link.url)
			}
			.onChange(of: link) { isSharing = false }
	}
}
