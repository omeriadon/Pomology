import SwiftUI

/// One finish, in a capsule of the material it's made of.
struct FinishCapsule: View {
	let finish: Finish
	let isSelected: Bool
	/// Takes all the width it's offered, for a grid.
	var fillsWidth = false
	let choose: () -> Void

	var body: some View {
		let appearance = finish.shownAppearance
		Button(action: choose) {
			Text(finish.name)
				.font(.subheadline.weight(.medium))
				.frame(maxWidth: fillsWidth ? .infinity : nil)
				.padding(.vertical, 10)
				.padding(.horizontal, fillsWidth ? 6 : 16)
				.foregroundStyle(appearance.prefersLightText ? .white : .black)
				.background { FinishFill(appearance: appearance) }
				.contentShape(.capsule)
		}
		.buttonStyle(FinishButtonStyle())
		.overlay {
			// Outside the capsule, so it never covers the finish.
			Capsule()
				.inset(by: -3.5)
				.stroke(.primary, lineWidth: 3)
				.opacity(isSelected ? 1 : 0)
				.animation(.easeInOut(duration: 0.2), value: isSelected)
				.allowsHitTesting(false)
		}
		.accessibilityAddTraits(isSelected ? [.isSelected] : [])
	}
}

private struct FinishButtonStyle: ButtonStyle {
	func makeBody(configuration: Configuration) -> some View {
		configuration.label
			.scaleEffect(configuration.isPressed ? 0.95 : 1)
			.animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
	}
}
