import SwiftUI

/// One wallpaper tile used in the Wallpapers browser and on Device and System pages.
struct WallpaperCard: View {
	@Environment(\.colorScheme) private var colorScheme
	let wallpaper: Wallpaper
	let subtitle: String?
	let action: () -> Void

	private var previewAsset: String {
		if colorScheme == .dark, let dark = wallpaper.darkAsset {
			return dark
		}
		return wallpaper.asset
	}

	var body: some View {
		Button(action: action) {
			VStack(alignment: .leading, spacing: 8) {
				ZStack(alignment: .topTrailing) {
					CatalogueImage(previewAsset, contentMode: .fill)
						.frame(minWidth: 0, maxWidth: .infinity)
						.aspectRatio(0.75, contentMode: .fit)
						.clipped()
						.clipShape(.rect(cornerRadius: 14, style: .continuous))
						.overlay {
							RoundedRectangle(cornerRadius: 14, style: .continuous)
								.strokeBorder(.primary.opacity(0.1), lineWidth: 1)
						}

					if wallpaper.hasDarkVariant {
						Image(systemName: "circle.lefthalf.filled")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.white)
							.padding(6)
							.background(.ultraThinMaterial, in: Circle())
							.environment(\.colorScheme, .dark)
							.padding(8)
							.accessibilityLabel("Light and dark versions")
					}
				}

				VStack(alignment: .leading, spacing: 2) {
					Text(wallpaper.name)
						.font(.subheadline.weight(.medium))
						.foregroundStyle(.primary)
						.lineLimit(1)
					if let subtitle, !subtitle.isEmpty {
						Text(subtitle)
							.font(.caption)
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
				}
			}
			.contentShape(.rect)
		}
		.buttonStyle(.plain)
	}
}
