#if canImport(UIKit)
	import Haze
	import SwiftUI

	/// The blur behind the glass and around it, which softens the page so the clear glass stays readable.
	struct Halo: View, Animatable {
		/// How far past the glass the blur has faded by half, and how gradual the fade is.
		static let margin: CGFloat = 32
		static let feather: CGFloat = 60

		var progress: CGFloat

		var animatableData: CGFloat {
			get { progress }
			set { progress = newValue }
		}

		var body: some View {
			HazeEffect(
				maskProvider: RoundedRectangleMaskProvider(cornerRadius: 28 + Self.margin, blurRadius: Self.feather),
				maxBlurRadius: 2 * max(0, progress),
				// It's redrawn as it grows, and it's too soft for the lost detail to show.
				scale: 0.2
			)
		}
	}
#endif
