import SwiftUI

extension View {
	/// Adds a Share button to the toolbar that sends a `pomology://` link to this page, so whoever opens it lands here.
	func shareLinkToolbar(_ link: DeepLink, title: String) -> some View {
		toolbar {
			ToolbarItem(placement: .primaryAction) {
				ShareLink(item: link.url)
					.help("Share a link to \(title)")
					.accessibilityLabel("Share a link to \(title)")
			}
		}
	}
}
