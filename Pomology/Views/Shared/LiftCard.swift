import SwiftUI

extension View {
	/// Marks the view inside a `LiftCard`'s card that the tag flies into. It keeps its place but the tag is drawn over it.
	func liftSlot(_ isSlot: Bool) -> some View {
		modifier(LiftSlot(isSlot: isSlot))
	}
}

private struct LiftSlot: ViewModifier {
	let isSlot: Bool
	@Environment(\.liftSlotFrame) private var frame

	func body(content: Content) -> some View {
		if isSlot, let frame {
			content
				.onGeometryChange(for: CGRect.self) { $0.frame(in: .named("liftCard")) } action: { frame.wrappedValue = $0 }
				.hidden()
		} else {
			content
		}
	}
}

private extension EnvironmentValues {
	@Entry var liftSlotFrame: Binding<CGRect?>?
}

#if canImport(UIKit)
	import Haze
	import Portal

	/// A small tag that lifts into a clear glass card with Portal, blurring the page around it, and drops back onto the tag.
	///
	/// Portal resizes its viewport at once, and anything animating its size along with that slides in from a corner. So the
	/// viewport is only resized while the glass is still the size of the tag, and all the movement happens inside it.
	struct LiftCard<Tag: View, Card: View>: View {
		@ViewBuilder let tag: Tag
		@ViewBuilder let card: Card
		@Environment(\.accessibilityReduceMotion) private var reduceMotion
		/// Portal is holding the content above the page.
		@State private var isLifted = false
		/// The glass has grown into the card, or is on its way.
		@State private var isOpen = false
		/// The next step of opening or closing, cancelled when the other one starts.
		@State private var step: Task<Void, Never>?

		var body: some View {
			// Portal closes the lift by setting this to false, so the card shrinks first.
			Lift(isPresented: Binding { isLifted } set: { if !$0 { close() } }) {
				LiftStage(isLifted: isLifted, isOpen: isOpen, open: open, tag: tag, card: card)
			}
			.liftPlacement(.source(anchor: .top))
			.liftDismissal(.outsideInteraction)
			.liftFade(.never)
		}

		private func open() {
			step?.cancel()
			isLifted = true
			step = Task {
				// A frame for Portal to take the content before anything moves.
				try? await Task.sleep(for: .milliseconds(20))
				guard !Task.isCancelled else { return }
				isOpen = true
			}
		}

		private func close() {
			step?.cancel()
			isOpen = false
			step = Task {
				// Long enough for the tag to stop bouncing.
				try? await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 750))
				guard !Task.isCancelled else { return }
				isLifted = false
			}
		}
	}

	/// What's inside the lift, and all of its movement.
	///
	/// Portal puts its own animation on every change that comes from outside, which overrides ours. It leaves state in here
	/// alone, so `isOpen` is copied into it and animated from there.
	private struct LiftStage<Tag: View, Card: View>: View {
		let isLifted: Bool
		let isOpen: Bool
		let open: () -> Void
		let tag: Tag
		let card: Card
		@Environment(\.accessibilityReduceMotion) private var reduceMotion
		/// How open the glass is, and how far the tag has flown across and down, each from 0 to 1 and each on its own spring.
		@State private var glass: CGFloat = 0
		@State private var across: CGFloat = 0
		@State private var down: CGFloat = 0
		/// Where in the card the tag lands.
		@State private var slot: CGRect?
		@State private var cardWidth: CGFloat = 0

		var body: some View {
			let shape = RoundedRectangle(cornerRadius: 14 + 14 * min(1, max(0, glass)), style: .continuous)
			Morph(isLifted: isLifted, progress: glass) {
				Halo(progress: glass)
					.allowsHitTesting(false)
					.accessibilityHidden(true)
				card
					.environment(\.liftSlotFrame, $slot)
					.coordinateSpace(.named("liftCard"))
					.fixedSize()
					.onGeometryChange(for: CGFloat.self) { $0.size.width } action: { cardWidth = $0 }
					.scaleEffect(0.7 + 0.3 * glass, anchor: .top)
					.opacity(min(1, max(0, glass)))
					.allowsHitTesting(isOpen)
					.accessibilityHidden(!isOpen)
					.frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
					.clipShape(shape)
					.glassEffect(.clear.interactive(), in: shape)
				// The one tag, which travels between the page and its row in the card.
				Button(action: open) { tag.fixedSize() }
					.buttonStyle(.plain)
					.allowsHitTesting(!isOpen)
					// A card with no row for it has nowhere to put it.
					.opacity(slot == nil ? 1 - min(1, max(0, glass)) : 1)
					.modifier(Pop(trigger: isOpen, isEnabled: !reduceMotion))
					.offset(x: ((slot?.midX ?? cardWidth / 2) - cardWidth / 2) * across, y: (slot?.minY ?? 0) * down)
				// Hidden copies, only there to be measured.
				tag.fixedSize().hidden().accessibilityHidden(true)
				card.fixedSize().hidden().accessibilityHidden(true)
			}
			.onChange(of: isOpen) { _, isOpen in move(to: isOpen ? 1 : 0) }
		}

		/// The tag is looser than the glass, and looser across than down, so it swings into its row. Closing bounces less, so the
		/// glass doesn't shrink far past the tag, and the tag doesn't fly over the name above it.
		private func move(to end: CGFloat) {
			let opening = end == 1
			withAnimation(reduceMotion ? nil : .spring(response: opening ? 0.48 : 0.38, dampingFraction: opening ? 0.6 : 0.74)) {
				glass = end
			}
			withAnimation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.42)) {
				across = end
			}
			withAnimation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: opening ? 0.56 : 0.7)) {
				down = end
			}
		}
	}

	/// The blur behind the glass and around it, which softens the page so the clear glass stays readable.
	private struct Halo: View, Animatable {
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
				maxBlurRadius: 5 * max(0, progress),
				// It's redrawn as it grows, and it's too soft for the lost detail to show.
				scale: 0.2
			)
		}
	}

	/// Squashes the tag as it takes off, swells it in flight, and squashes it again as it lands.
	private struct Pop: ViewModifier {
		let trigger: Bool
		let isEnabled: Bool

		func body(content: Content) -> some View {
			if isEnabled {
				content.keyframeAnimator(initialValue: CGSize(width: 1, height: 1), trigger: trigger) { view, scale in
					view.scaleEffect(scale)
				} keyframes: { _ in
					KeyframeTrack(\.width) {
						CubicKeyframe(1.3, duration: 0.16)
						CubicKeyframe(0.9, duration: 0.15)
						SpringKeyframe(1, duration: 0.5, spring: Spring(response: 0.28, dampingRatio: 0.4))
					}
					KeyframeTrack(\.height) {
						CubicKeyframe(0.85, duration: 0.07)
						CubicKeyframe(1.35, duration: 0.14)
						CubicKeyframe(0.88, duration: 0.12)
						SpringKeyframe(1, duration: 0.5, spring: Spring(response: 0.28, dampingRatio: 0.4))
					}
				}
			} else {
				content
			}
		}
	}

	/// Lays out the blur, the glass, the tag, and hidden copies of the tag and card, with the blur and glass somewhere between
	/// shut, at 0, and open, at 1. Everything hangs from the top, so the glass grows downwards from the tag.
	///
	/// While lifted it always takes up the card's size, so the viewport doesn't change during the animation.
	private struct Morph: Layout {
		let isLifted: Bool
		var progress: CGFloat

		var animatableData: CGFloat {
			get { progress }
			set { progress = newValue }
		}

		func sizeThatFits(proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
			subviews[isLifted ? 4 : 3].sizeThatFits(.unspecified)
		}

		func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
			let tag = subviews[3].sizeThatFits(.unspecified)
			let card = subviews[4].sizeThatFits(.unspecified)
			// A bounce past shut can't turn the glass inside out.
			let size = CGSize(
				width: max(tag.width * 0.8, tag.width + (card.width - tag.width) * progress),
				height: max(tag.height * 0.8, tag.height + (card.height - tag.height) * progress)
			)
			let top = CGPoint(x: bounds.midX, y: bounds.minY)

			let reach = Halo.margin + Halo.feather
			subviews[0].place(
				at: CGPoint(x: top.x, y: top.y - reach),
				anchor: .top,
				proposal: ProposedViewSize(width: size.width + reach * 2, height: size.height + reach * 2)
			)
			subviews[1].place(at: top, anchor: .top, proposal: ProposedViewSize(size))
			for index in 2 ... 4 {
				subviews[index].place(at: top, anchor: .top, proposal: .unspecified)
			}
		}
	}
#endif
