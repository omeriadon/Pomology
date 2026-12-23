#if canImport(UIKit)
	import Haze
	import SwiftUI

	/// The blur behind the card and around it, which softens the page so the card stays readable.
	struct Halo: View, Animatable {
		/// How far past the glass the blur has faded by half, and how gradual the fade is.
		static let margin: CGFloat = 32
		static let feather: CGFloat = 60

		var progress: CGFloat
		/// Adds soft white, or black in Dark Mode, that fades out with the blur. For a card with no glass.
		var isBacked = false
		@Environment(\.colorScheme) private var colorScheme

		var animatableData: CGFloat {
			get { progress }
			set { progress = newValue }
		}

		var body: some View {
			HazeEffect(
				maskProvider: RoundedRectangleMaskProvider(cornerRadius: 28 + Self.margin, blurRadius: Self.feather),
				maxBlurRadius: (isBacked ? 3 : 2) * max(0, progress),
				// It's redrawn as it grows, and it's too soft for the lost detail to show.
				scale: 0.2
			)
			.overlay {
				if isBacked {
					RoundedRectangle(cornerRadius: 28 + Self.margin, style: .continuous)
						.fill(colorScheme == .dark ? .black : .white)
						// Blurring spreads it both ways, so it's solid behind the card and gone by the edge of the blur.
						.padding(Self.feather)
						.blur(radius: Self.feather / 2)
						.opacity(0.88 * min(1, max(0, progress)))
				}
			}
		}
	}
#endif
