import SwiftUI

/// Everything a lens's card shows, already formatted.
struct LensDetails {
	struct Fact: Identifiable {
		let id: String
		let label: String
		let value: String
		let symbol: String
		let tint: Color
	}

	let title: String
	let subtitle: String
	let optics: [Fact]
	let capture: [Fact]
	/// The 35 mm equivalents of every lens on the same side, for comparing how much each one sees.
	let focalLengths: [Double]
	let focalLength: Double?

	var isEmpty: Bool { optics.isEmpty && capture.isEmpty }
}

/// A lens that opens into its details. On iPhone and iPad it lifts out of the drawing and into the card with Portal, the way
/// the status tag does. The Mac shows the card in a popover.
struct LensButton: View {
	let details: LensDetails
	let diameter: CGFloat
	@State private var isShowing = false

	var body: some View {
		#if canImport(UIKit)
			LiftCard(tagRadius: diameter / 2) {
				lens
			} card: {
				LensCard(details: details, diameter: diameter)
			}
		#else
			Button {
				isShowing = true
			} label: {
				lens
			}
			.buttonStyle(.plain)
			.popover(isPresented: $isShowing, arrowEdge: .bottom) {
				LensCard(details: details, diameter: diameter)
			}
		#endif
	}

	private var lens: some View {
		LensGlass(diameter: diameter)
			// Easier to hit than the lens is big, without reaching far into the next one.
			.contentShape(Circle().inset(by: -4))
			.accessibilityElement()
			.accessibilityLabel(details.title)
			.accessibilityHint("Shows its details")
	}
}

/// What's known about one lens: how it sees on the left, and what it does with it on the right.
struct LensCard: View {
	let details: LensDetails
	let diameter: CGFloat

	var body: some View {
		VStack(alignment: .leading, spacing: 20) {
			HStack(spacing: 12) {
				LensGlass(diameter: diameter)
					.liftSlot(true)
					.accessibilityHidden(true)
				VStack(alignment: .leading, spacing: 2) {
					Text(details.title)
						.font(.headline)
					Text(details.subtitle)
						.font(.footnote)
						.foregroundStyle(.secondary)
				}
				.fixedSize(horizontal: false, vertical: true)
				if let focalLength = details.focalLength, details.focalLengths.count > 1 {
					Spacer(minLength: 12)
					FrameComparison(focalLengths: details.focalLengths, current: focalLength)
				}
			}
			HStack(alignment: .top, spacing: 20) {
				column("Lens", details.optics)
				column("Capture", details.capture)
			}
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 20)
	}

	@ViewBuilder private func column(_ title: LocalizedStringKey, _ facts: [LensDetails.Fact]) -> some View {
		if !facts.isEmpty {
			VStack(alignment: .leading, spacing: 16) {
				Text(title)
					.font(.headline)
				ForEach(facts) { fact in
					VStack(alignment: .leading, spacing: 4) {
						TintedPill(title: fact.value, symbol: fact.symbol, tint: fact.tint)
						Text(fact.label)
							.font(.footnote)
							.foregroundStyle(.secondary)
					}
					.accessibilityElement(children: .ignore)
					.accessibilityLabel(fact.label)
					.accessibilityValue(fact.value)
				}
			}
		}
	}
}

/// A lens seen from the front. It's the same in the drawing and the card, so it can fly from one to the other.
struct LensGlass: View {
	let diameter: CGFloat

	var body: some View {
		ZStack {
			Circle()
				.fill(LinearGradient(colors: [Color(white: 0.62), Color(white: 0.34)], startPoint: .topLeading, endPoint: .bottomTrailing))
			Circle()
				.fill(Color(white: 0.05))
				.padding(diameter * 0.07)
			Circle()
				.fill(RadialGradient(
					colors: [.black, Color(red: 0.07, green: 0.09, blue: 0.2), Color(red: 0.2, green: 0.24, blue: 0.46)],
					center: .center, startRadius: diameter * 0.08, endRadius: diameter * 0.3
				))
				.padding(diameter * 0.21)
			Circle()
				.strokeBorder(.white.opacity(0.16), lineWidth: max(diameter * 0.015, 0.5))
				.padding(diameter * 0.21)
			Ellipse()
				.fill(.white.opacity(0.6))
				.frame(width: diameter * 0.13, height: diameter * 0.08)
				.rotationEffect(.degrees(-40))
				.offset(x: -diameter * 0.13, y: -diameter * 0.14)
		}
		.frame(width: diameter, height: diameter)
	}
}

/// How much of the scene each lens takes in, with this one filled. A lens with twice the focal length sees half as far across.
private struct FrameComparison: View {
	let focalLengths: [Double]
	let current: Double
	private let width: CGFloat = 84

	var body: some View {
		let widest = focalLengths.min() ?? current
		ZStack {
			ForEach(Set(focalLengths).sorted(), id: \.self) { focalLength in
				let isCurrent = focalLength == current
				let across = width * widest / focalLength
				let shape = RoundedRectangle(cornerRadius: min(6, across * 0.12), style: .continuous)
				shape
					.fill(isCurrent ? AnyShapeStyle(.tint.opacity(0.22)) : AnyShapeStyle(.clear))
					.strokeBorder(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(0.25)), lineWidth: isCurrent ? 1.5 : 1)
					.frame(width: across, height: across * 0.75)
			}
		}
		.frame(width: width, height: width * 0.75)
		.accessibilityHidden(true)
	}
}
