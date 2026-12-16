import SwiftUI

/// Apple's icon for an OS, from Apple or a copy of it.
/// The version number stands in until it arrives, or when there's no icon.
struct SystemIcon: View {
	@Environment(\.colorScheme) private var scheme
	@Environment(\.windowColorScheme) private var windowScheme
	let system: OperatingSystem
	let size: CGFloat

	var body: some View {
		Group {
			if let asset = system.icon.asset {
				Image(asset)
					.resizable()
					.scaledToFit()
					// Picking a row shouldn't change its icon.
					.environment(\.colorScheme, windowScheme ?? scheme)
			} else {
				RemoteImage(url: system.icon.value) { placeholder }
			}
		}
		.frame(width: size, height: size)
		.accessibilityHidden(true)
	}

	private var placeholder: some View {
		// Apple draws iPhone and iPad icons as rounded squares, and Mac and Watch ones as circles.
		let shape = system.platform == .iOS || system.platform == .iPadOS
			? AnyShape(.rect(cornerRadius: size * 0.22, style: .continuous))
			: AnyShape(.circle)
		return shape
			.fill(.quaternary)
			// Apple's artwork has a little space around it, so this does too.
			.padding(size * 0.05)
			.overlay {
				Text(system.key.number)
					.font(.system(size: size * 0.36, design: .monospaced))
					.foregroundStyle(.secondary)
			}
	}
}
