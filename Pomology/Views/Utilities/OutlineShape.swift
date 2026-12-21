import SwiftUI

/// An outline drawn to scale, with the screen inside it when there is one. Corners follow Apple's drawing where it gives their profile, and are square where nothing is known.
struct OutlineShape: View {
	let width: Double
	let height: Double
	let cornerRadius: Double
	var profile: [CGPoint]?
	let scale: Double
	let tint: Color
	var screen: DeviceOutline.Screen?
	var caption: String?

	init(outline: DeviceOutline, scale: Double, tint: Color, showsScreen: Bool) {
		width = outline.width
		height = outline.height
		cornerRadius = 0
		profile = outline.profile
		self.scale = scale
		self.tint = tint
		screen = showsScreen ? outline.screen : nil
		caption = nil
	}

	init(width: Double, height: Double, cornerRadius: Double, scale: Double, tint: Color, caption: String?) {
		self.width = width
		self.height = height
		self.cornerRadius = cornerRadius
		self.scale = scale
		self.tint = tint
		screen = nil
		self.caption = caption
	}

	var body: some View {
		let corner = cornerRadius * scale
		ZStack(alignment: .topLeading) {
			CornerOutline(profile: profile?.map { CGPoint(x: $0.x * scale, y: $0.y * scale) }, radius: corner)
				.fill(tint.opacity(0.12))
			CornerOutline(profile: profile?.map { CGPoint(x: $0.x * scale, y: $0.y * scale) }, radius: corner)
				.stroke(tint, lineWidth: 1.5)
			if let screen {
				CornerOutline(profile: screen.profile?.map { CGPoint(x: $0.x * scale, y: $0.y * scale) }, radius: screen.cornerRadius * scale)
					.fill(tint.opacity(0.18))
					.frame(width: screen.width * scale, height: screen.height * scale)
					.offset(x: screen.x * scale, y: screen.y * scale)
			}
			if let caption {
				Text(caption)
					.font(.caption)
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity, maxHeight: .infinity)
			}
		}
		.frame(width: width * scale, height: height * scale)
		.accessibilityElement()
		.accessibilityLabel("Outline, \(width.trimmed()) by \(height.trimmed()) millimetres")
	}
}
