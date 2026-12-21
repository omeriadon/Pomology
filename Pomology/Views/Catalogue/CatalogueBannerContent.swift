import SwiftUI

/// The glass capsule itself: the ring, what's happening, and how far it's got.
struct CatalogueBannerContent: View {
	let phase: CatalogueStore.Phase
	/// Shown while something downloads, so it can be stopped.
	var onCancel: (() -> Void)?

	var body: some View {
		HStack(spacing: 12) {
			CatalogueProgressRing(phase: phase, lineWidth: 3.5)
				.font(.system(size: 12, weight: .bold))
				.frame(width: 32, height: 32)

			VStack(alignment: .leading, spacing: 1) {
				Text(phase.title)
					.font(.subheadline.weight(.semibold))
					.contentTransition(.interpolate)
				Text(phase.detail)
					.font(.caption)
					.foregroundStyle(.secondary)
					.lineLimit(2)
					.monospacedDigit()
					.contentTransition(.numericText(value: phase.fraction ?? 0))
			}
			.frame(maxWidth: .infinity, alignment: .leading)

			if let fraction = phase.fraction, phase.isBusy {
				Text(fraction, format: .percent.precision(.fractionLength(0)))
					.font(.caption.weight(.semibold))
					.monospacedDigit()
					.foregroundStyle(.tint)
					.contentTransition(.numericText(value: fraction))
			} else {
				Image(systemName: "chevron.right")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.tertiary)
					.accessibilityHidden(true)
			}

			if let onCancel, phase.isBusy {
				Button(role: .cancel) {
					onCancel()
				} label: {
					Image(systemName: "xmark")
						.font(.caption.weight(.bold))
				}
				.buttonStyle(.glass)
				.buttonBorderShape(.circle)
				.controlSize(.small)
				.accessibilityLabel("Cancel download")
			}
		}
		.animation(.smooth, value: phase)
		.padding(.leading, 8)
		.padding(.trailing, 16)
		.padding(.vertical, 8)
		.frame(maxWidth: 440)
		.glassEffect(.regular.tint(phase.tint.opacity(0.22)).interactive(), in: .capsule)
		.shadow(color: phase.tint.opacity(0.25), radius: 18, y: 6)
		.padding(.horizontal, 16)
		.tint(phase.tint)
	}
}

/// Shows how a download is going: it spins while there's no measure yet, fills as it goes, and turns into a tick when done.
struct CatalogueProgressRing: View {
	let phase: CatalogueStore.Phase
	var lineWidth: CGFloat = 3.5
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	var body: some View {
		ZStack {
			track
				.stroke(phase.tint.opacity(0.18), lineWidth: lineWidth)

			// Always here, so it drains and refills rather than being swapped for the spinner.
			track
				.trim(from: 0, to: phase.ringFraction ?? 0)
				.stroke(phase.tint, style: stroke)
				.rotationEffect(.degrees(-90))
				.opacity(phase.ringFraction == nil ? 0 : 1)

			if phase.ringFraction == nil {
				spinner
					.transition(.opacity)
			}

			Image(systemName: phase.symbol)
				.foregroundStyle(phase.tint)
				.contentTransition(reduceMotion ? .opacity : .symbolEffect(.replace))
		}
		.animation(.smooth(duration: 0.45), value: phase)
		.accessibilityHidden(true)
	}

	/// The angle comes from the clock, so it never jumps when the view updates.
	private var spinner: some View {
		TimelineView(.animation(paused: reduceMotion)) { context in
			let cycle = 1.2
			let turn = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: cycle) / cycle
			track
				.trim(from: 0, to: 0.3)
				.stroke(
					AngularGradient(
						colors: [phase.tint.opacity(0), phase.tint],
						center: .center,
						startAngle: .zero,
						endAngle: .degrees(108)
					),
					style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt)
				)
				.rotationEffect(.degrees(reduceMotion ? -90 : turn * 360))
		}
	}

	/// Inset by half the line, so the stroke stays inside the frame.
	private var track: some InsettableShape {
		Circle().inset(by: lineWidth / 2)
	}

	private var stroke: StrokeStyle {
		StrokeStyle(lineWidth: lineWidth, lineCap: .round)
	}
}
