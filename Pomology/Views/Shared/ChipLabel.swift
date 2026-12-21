import SwiftUI

/// The name, with the Apple logo before it and the tier under it.
struct ChipLabel: View {
	let title: String
	let caption: String?
	let palette: ChipPalette
	let width: CGFloat
	let height: CGFloat
	let showsLogo: Bool

	private var compact: Bool { height < 56 }

	private var nameSize: CGFloat {
		compact ? min(height * 0.42, width * 0.36) : min(height * 0.32, width * 0.28)
	}

	private var captionSize: CGFloat {
		min(min(width, height) * (compact ? 0.13 : 0.11), nameSize * 0.42)
	}

	var body: some View {
		VStack(spacing: caption == nil ? 0 : captionSize * 0.3) {
			HStack(spacing: nameSize * 0.16) {
				if showsLogo {
					Image(systemName: "apple.logo")
						.font(.system(size: nameSize * 0.78, weight: .medium))
						.baselineOffset(nameSize * 0.04)
				}
				Text(title)
					.font(.system(size: nameSize, weight: .semibold))
					.tracking(nameSize * -0.02)
			}
			if let caption {
				Text(caption.uppercased())
					.font(.system(size: captionSize, weight: .semibold))
					.tracking(captionSize * 0.06)
					.opacity(0.85)
			}
		}
		.foregroundStyle(palette.ink)
		.lineLimit(1)
		.minimumScaleFactor(0.6)
	}
}
