import SwiftUI

struct SwatchDot: View {
	let hex: UInt32
	let size: CGFloat

	var body: some View {
		Circle()
			.fill(Color(hex: hex).gradient)
			.frame(width: size, height: size)
			.overlay {
				Circle()
					.strokeBorder(.primary.opacity(0.16), lineWidth: size >= 24 ? 1 : 0.75)
			}
			.accessibilityHidden(true)
	}
}

private extension Color {
	init(hex: UInt32) {
		self.init(
			.sRGB,
			red: Double((hex >> 16) & 0xFF) / 255,
			green: Double((hex >> 8) & 0xFF) / 255,
			blue: Double(hex & 0xFF) / 255
		)
	}
}
