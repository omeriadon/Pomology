#if canImport(UIKit)
	import Haze
	import SwiftUI

	/// The blur behind the card and around it, which softens the page so the card stays readable.
	struct Halo: View, Animatable {
		/// How far past the glass the blur has faded by half, and how gradual the fade is.
		static let margin: CGFloat = 32
		private var feather: CGFloat { Self.feather(isStrong: isStrong) }

		/// How far past the card the whole effect reaches.
		static func reach(isStrong: Bool) -> CGFloat { margin + feather(isStrong: isStrong) }

		private static func feather(isStrong: Bool) -> CGFloat { isStrong ? 130 : Tuning.liftSpread }

		var progress: CGFloat
		/// A stronger blur that fades out over a longer distance, with soft white behind the card, or black in Dark Mode. For a card with no glass.
		var isStrong = false
		@Environment(\.colorScheme) private var colorScheme

		var animatableData: CGFloat {
			get { progress }
			set { progress = newValue }
		}

		var body: some View {
			HazeEffect(
				maskProvider: RoundedRectangleMaskProvider(cornerRadius: 28 + Self.margin, blurRadius: feather),
				maxBlurRadius: (isStrong ? 5 : Tuning.liftBlur) * max(0, progress),
				// It's redrawn as it grows, and it's too soft for the lost detail to show.
				scale: 0.2
			)
			.overlay {
				if isStrong {
					RoundedRectangle(cornerRadius: 28 + Self.margin, style: .continuous)
						.fill(colorScheme == .dark ? .black : .white)
						// Spread so far that it has no visible edge, only a gentle middle that fades away with the blur.
						.padding(feather)
						.blur(radius: feather / 2)
						.opacity(0.7 * min(1, max(0, progress)))
				}
			}
		}
	}
#endif
