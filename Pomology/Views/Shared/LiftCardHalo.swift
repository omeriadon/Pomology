#if canImport(UIKit)
	import Haze
	import SwiftUI

	/// The blur behind the card and around it, which softens the page so the card stays readable.
	struct Halo: View, Animatable {
		/// How far past the glass the blur has faded by half, and how gradual the fade is.
		static let margin: CGFloat = 32
		private var feather: CGFloat { Self.feather(isBacked: isBacked) }

		/// How far past the card the whole effect reaches.
		static func reach(isBacked: Bool) -> CGFloat { margin + feather(isBacked: isBacked) }

		private static func feather(isBacked: Bool) -> CGFloat { isBacked ? 130 : 60 }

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
				maskProvider: RoundedRectangleMaskProvider(cornerRadius: 28 + Self.margin, blurRadius: feather),
				maxBlurRadius: (isBacked ? 3 : 2) * max(0, progress),
				// It's redrawn as it grows, and it's too soft for the lost detail to show.
				scale: 0.2
			)
			.overlay {
				if isBacked {
					RoundedRectangle(cornerRadius: 28 + Self.margin, style: .continuous)
						.fill(colorScheme == .dark ? .black : .white)
						// Spread so far that it has no visible edge, only a gentle middle that fades away with the blur.
						.padding(feather)
						.blur(radius: feather / 2)
						// Black looks heavier than white at the same strength.
						.opacity((colorScheme == .dark ? 0.35 : 0.6) * min(1, max(0, progress)))
				}
			}
		}
	}
#endif
