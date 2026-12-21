import SwiftUI

/// A light sweep across a soft shape, for a photo that's on its way.
struct CatalogueImagePlaceholder: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@State private var shimmering = false

	var body: some View {
		RoundedRectangle(cornerRadius: 12, style: .continuous)
			.fill(.quaternary.opacity(0.5))
			.overlay {
				if !reduceMotion {
					LinearGradient(
						colors: [.clear, .primary.opacity(0.08), .clear],
						startPoint: shimmering ? UnitPoint(x: 1, y: 0.5) : UnitPoint(x: -0.6, y: 0.5),
						endPoint: shimmering ? UnitPoint(x: 1.6, y: 0.5) : UnitPoint(x: 0, y: 0.5)
					)
					.clipShape(.rect(cornerRadius: 12, style: .continuous))
					.onAppear {
						withAnimation(.linear(duration: 1.6).repeatForever(autoreverses: false)) {
							shimmering = true
						}
					}
				}
			}
			.overlay {
				Image(systemName: "photo")
					.font(.title3)
					.foregroundStyle(.tertiary)
			}
			.accessibilityLabel("Loading photo")
	}
}
