import SwiftUI

/// The whole invitation at its own proportions, so none of it is cropped.
struct InviteArt: View {
	let invite: PastEvent.Invite

	var body: some View {
		// Invitations are all 13:16, so the space is held before the photo arrives and nothing below it jumps.
		Color.clear
			.aspectRatio(13 / 16, contentMode: .fit)
			.overlay {
				CatalogueImage(invite.asset, quality: .large)
					.accessibilityLabel("Apple's invitation")
			}
			.frame(maxWidth: .infinity)
	}
}
