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

		private static func feather(isStrong: Bool) -> CGFloat { isStrong ? 130 : 60 }

		var progress: CGFloat
		/// A stronger blur that fades out over a longer distance, for a card with no glass.
		var isStrong = false

		var animatableData: CGFloat {
			get { progress }
			set { progress = newValue }
		}

		var body: some View {
			HazeEffect(
				maskProvider: RoundedRectangleMaskProvider(cornerRadius: 28 + Self.margin, blurRadius: feather),
				maxBlurRadius: (isStrong ? 3 : 2) * max(0, progress),
				// It's redrawn as it grows, and it's too soft for the lost detail to show.
				scale: 0.2
			)
		}
	}
#endif
