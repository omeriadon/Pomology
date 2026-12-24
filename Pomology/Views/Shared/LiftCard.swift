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

	/// A small tag that lifts into a glass card with Portal, blurring the page around it, and drops back onto the tag.
	/// The card opens centred on the tag, moved only as far as it needs to stay inside the window.
	///
	/// Portal resizes its viewport at once, and anything animating its size along with that slides in from a corner. So the
	/// viewport is only resized while the glass is still the size of the tag, and all the movement happens inside it.
	struct LiftCard<Tag: View, Card: View>: View {
		/// How much the tag squashes and swells in flight, where 1 suits a small tag. A wide one needs less, or it leaves the window.
		var pop: CGFloat = 1
		/// Whether the card is glass. Without it, the card floats on a stronger blur.
		var hasGlass = true
		@ViewBuilder let tag: Tag
		@ViewBuilder let card: Card
		@Environment(\.accessibilityReduceMotion) private var reduceMotion
		/// Portal is holding the content above the page.
		@State private var isLifted = false
		/// The glass has grown into the card, or is on its way.
		@State private var isOpen = false
		/// How far the open card is from hanging straight down from the tag.
		@State private var shift = CGSize.zero
		/// The next step of opening or closing, cancelled when the other one starts.
		@State private var step: Task<Void, Never>?

		var body: some View {
			// Portal closes the lift by setting this to false, so the card shrinks first.
			Lift(isPresented: Binding { isLifted } set: { if !$0 { close() } }) {
				LiftStage(isLifted: isLifted, isOpen: isOpen, shift: shift, pop: pop, hasGlass: hasGlass, open: open, tag: tag, card: card)
			}
			.liftPlacement(.source(anchor: .top, offset: shift))
			// `shift` already keeps the card in the window. If Portal moved it as well, the tag would jump by the difference.
			.liftAvoidance(.unrestricted)
			.liftDismissal(.outsideInteraction)
			.liftFade(.never)
		}

		private func open(shift: CGSize) {
			step?.cancel()
			// Opened again while closing, it's still where the last shift put it.
			if !isLifted { self.shift = shift }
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
		let shift: CGSize
		let pop: CGFloat
		let hasGlass: Bool
		let open: (CGSize) -> Void
		let tag: Tag
		let card: Card
		@Environment(\.accessibilityReduceMotion) private var reduceMotion
		@Environment(\.liftGeometry) private var geometry
		@Environment(\.windowWidth) private var windowWidth
		/// Space kept between the open card and the window's horizontal safe area edges.
		private static var horizontalMargin: CGFloat { 16 }
		/// How open the glass is, how far everything has moved from the tag's place to the card's, and how far the tag has flown
		/// across and down inside the card, each from 0 to 1 and each on its own spring.
		@State private var glass: CGFloat = 0
		@State private var travel: CGFloat = 0
		@State private var across: CGFloat = 0
		@State private var down: CGFloat = 0
		/// Where in the card the tag lands.
		@State private var slot: CGRect?
		@State private var cardSize = CGSize.zero
		@State private var tagWidth: CGFloat = 0
		/// How far past the card its contents can bounce when there's no glass around them.
		private static var bounceRoom: CGFloat { 28 }
		/// The furthest the tag goes past where it lands, or past its own edges as it swells, so it stays in the window.
		private static var tagOvershoot: CGFloat { 10 }

		/// `pop`, or less for a tag so wide that it would swell out of the window.
		private var fittedPop: CGFloat {
			// It swells by 30% of its width, half of it on each side.
			tagWidth > 0 ? min(pop, Self.tagOvershoot / (0.15 * tagWidth)) : pop
		}

		/// How far across the card the tag flies.
		private var flight: CGFloat { (slot?.midX ?? cardSize.width / 2) - cardSize.width / 2 }

		/// Loose for a short flight, and steadier the further the tag flies, so the bounce never passes `tagOvershoot`.
		private var acrossDamping: CGFloat {
			let loosest: CGFloat = 0.42
			guard abs(flight) > Self.tagOvershoot else { return loosest }
			let decay = log(abs(flight) / Self.tagOvershoot)
			return max(loosest, decay / (CGFloat.pi * CGFloat.pi + decay * decay).squareRoot())
		}

		private var maxCardWidth: CGFloat? {
			windowWidth.map { max(0, $0 - Self.horizontalMargin * 2) }
		}

		var body: some View {
			let shape = RoundedRectangle(cornerRadius: 14 + 14 * min(1, max(0, glass)), style: .continuous)
			Morph(isLifted: isLifted, shift: isLifted ? shift : .zero, progress: glass, travel: travel, maxWidth: maxCardWidth, reach: Halo.reach(isStrong: !hasGlass)) {
				// Only while lifted. Even with no blur it would keep sampling the page as it scrolls.
				ZStack {
					if isLifted {
						Halo(progress: glass, isStrong: !hasGlass)
							.transition(.identity)
					}
				}
				.allowsHitTesting(false)
				.accessibilityHidden(true)
				card
					.environment(\.liftSlotFrame, $slot)
					.coordinateSpace(.named("liftCard"))
					.frame(width: cardSize.width > 0 ? cardSize.width : nil)
					.fixedSize(horizontal: cardSize.width == 0, vertical: true)
					.scaleEffect(0.7 + 0.3 * glass, anchor: .top)
					.opacity(min(1, max(0, glass)))
					.allowsHitTesting(isOpen)
					.accessibilityHidden(!isOpen)
					.frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
					// With no glass there's no edge to keep to, so leave room for the bounce. Otherwise the text is cut off where it passes the edge.
					.clipShape(shape.inset(by: hasGlass ? 0 : -Self.bounceRoom))
					.glassEffect(hasGlass ? .regular.interactive() : .identity, in: shape)
				// The one tag, which travels between the page and its row in the card.
				Button { open(shiftToCentre()) } label: { tag.fixedSize() }
					.buttonStyle(.plain)
					.allowsHitTesting(!isOpen)
					// A card with no row for it has nowhere to put it.
					.opacity(slot == nil ? 1 - min(1, max(0, glass)) : 1)
					.modifier(Pop(trigger: isOpen, strength: fittedPop, isEnabled: !reduceMotion))
					.offset(x: flight * across, y: (slot?.minY ?? 0) * down)
				// Hidden copies, only there to be measured.
				tag.fixedSize().hidden().accessibilityHidden(true)
					.onGeometryChange(for: CGFloat.self, of: \.size.width) { tagWidth = $0 }
				card
					.hidden()
					.accessibilityHidden(true)
					.onGeometryChange(for: CGSize.self) { $0.size } action: { cardSize = $0 }
			}
			.onChange(of: isOpen) { _, isOpen in move(to: isOpen ? 1 : 0) }
		}

		/// How far to move the card from hanging under the tag to being centred on it, kept inside the window.
		private func shiftToCentre() -> CGSize {
			guard let view = geometry?.sourceView, let window = view.window else { return .zero }
			let source = view.convert(view.bounds, to: window)
			// Centred when it doesn't fit, which is what Portal does too.
			func fit(_ start: CGFloat, _ length: CGFloat, from lower: CGFloat, to upper: CGFloat) -> CGFloat {
				length > upper - lower ? (lower + upper - length) / 2 : min(max(start, lower), upper - length)
			}
			let safe = window.bounds.inset(by: window.safeAreaInsets)
			let hanging = CGPoint(x: source.midX - cardSize.width / 2, y: source.minY)
			let x = fit(hanging.x, cardSize.width, from: safe.minX + Self.horizontalMargin, to: safe.maxX - Self.horizontalMargin)
			let inSafeArea = fit(source.midY - cardSize.height / 2, cardSize.height, from: safe.minY + 8, to: safe.maxY - 8)
			let y = fit(inSafeArea, cardSize.height, from: window.bounds.minY, to: window.bounds.maxY)
			return CGSize(width: x - hanging.x, height: y - hanging.y)
		}

		/// The tag is looser than the glass, and looser across than down, so it swings into its row. Closing bounces less, so the
		/// glass doesn't shrink far past the tag, and the tag doesn't fly over the name above it.
		private func move(to end: CGFloat) {
			let opening = end == 1
			withAnimation(reduceMotion ? nil : .spring(response: opening ? Tuning.liftResponse : 0.38, dampingFraction: opening ? 0.6 : 0.74)) {
				glass = end
			}
			// Steadier than the rest, because it can cover much of the screen.
			withAnimation(reduceMotion ? nil : .spring(response: opening ? 0.46 : 0.4, dampingFraction: opening ? 0.78 : 0.88)) {
				travel = end
			}
			withAnimation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: acrossDamping)) {
				across = end
			}
			withAnimation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: opening ? 0.56 : 0.7)) {
				down = end
			}
		}
	}

	/// Squashes the tag as it takes off, swells it in flight, and squashes it again as it lands.
	private struct Pop: ViewModifier {
		let trigger: Bool
		let strength: CGFloat
		let isEnabled: Bool

		func body(content: Content) -> some View {
			if isEnabled {
				content.keyframeAnimator(initialValue: CGSize(width: 1, height: 1), trigger: trigger) { view, scale in
					view.scaleEffect(scale)
				} keyframes: { _ in
					KeyframeTrack(\.width) {
						CubicKeyframe(1 + 0.3 * strength, duration: 0.16)
						CubicKeyframe(1 - 0.1 * strength, duration: 0.15)
						SpringKeyframe(1, duration: 0.5, spring: Spring(response: 0.28, dampingRatio: 0.4))
					}
					KeyframeTrack(\.height) {
						CubicKeyframe(1 - 0.15 * strength, duration: 0.07)
						CubicKeyframe(1 + 0.35 * strength, duration: 0.14)
						CubicKeyframe(1 - 0.12 * strength, duration: 0.12)
						SpringKeyframe(1, duration: 0.5, spring: Spring(response: 0.28, dampingRatio: 0.4))
					}
				}
			} else {
				content
			}
		}
	}

	/// Lays out the blur, the glass, the tag, and hidden copies of the tag and card, with the blur and glass somewhere between
	/// shut, at 0, and open, at 1. Everything hangs from the top, so the glass grows downwards from the tag,
	/// while all of it moves by `shift` from the tag's place to the card's.
	///
	/// While lifted it always takes up the card's size, so the viewport doesn't change during the animation.
	private struct Morph: Layout {
		let isLifted: Bool
		let shift: CGSize
		var progress: CGFloat
		var travel: CGFloat
		let maxWidth: CGFloat?
		/// How far the blur goes past the card.
		let reach: CGFloat

		var animatableData: AnimatablePair<CGFloat, CGFloat> {
			get { AnimatablePair(progress, travel) }
			set {
				progress = newValue.first
				travel = newValue.second
			}
		}

		private var cardProposal: ProposedViewSize {
			ProposedViewSize(width: maxWidth, height: nil)
		}

		func sizeThatFits(proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
			isLifted ? subviews[4].sizeThatFits(cardProposal) : subviews[3].sizeThatFits(.unspecified)
		}

		func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
			let tag = subviews[3].sizeThatFits(.unspecified)
			let card = subviews[4].sizeThatFits(cardProposal)
			// A bounce past shut can't turn the glass inside out.
			let size = CGSize(
				width: max(tag.width * 0.8, tag.width + (card.width - tag.width) * progress),
				height: max(tag.height * 0.8, tag.height + (card.height - tag.height) * progress)
			)
			// The viewport is already where the card ends up, so this starts back at the tag.
			let top = CGPoint(x: bounds.midX - shift.width * (1 - travel), y: bounds.minY - shift.height * (1 - travel))

			subviews[0].place(
				at: CGPoint(x: top.x, y: top.y - reach),
				anchor: .top,
				proposal: ProposedViewSize(width: size.width + reach * 2, height: size.height + reach * 2)
			)
			subviews[1].place(at: top, anchor: .top, proposal: ProposedViewSize(size))
			subviews[2].place(at: top, anchor: .top, proposal: .unspecified)
			subviews[3].place(at: top, anchor: .top, proposal: .unspecified)
			subviews[4].place(at: top, anchor: .top, proposal: cardProposal)
		}
	}
#endif
