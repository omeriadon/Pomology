import SwiftUI

/// The whole invitation at its own proportions, so none of it is cropped.
struct InviteArt: View {
	let invite: PastEvent.Invite

	var body: some View {
		CatalogueImage(invite.asset, quality: .large)
			.frame(maxWidth: .infinity)
			.accessibilityLabel("Apple's invitation")
	}
}
