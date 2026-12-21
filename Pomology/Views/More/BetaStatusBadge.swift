import SwiftUI

/// A small coloured label for where a timeline is up to.
struct BetaStatusBadge: View {
	let status: BetaStatus

	var body: some View {
		Text(status.title)
			.font(.caption.weight(.semibold))
			.foregroundStyle(status.tint)
			.padding(.horizontal, 8)
			.padding(.vertical, 3)
			.background(status.tint.opacity(0.15), in: .capsule)
	}
}
