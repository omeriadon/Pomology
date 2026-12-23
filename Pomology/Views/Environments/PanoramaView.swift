import SwiftUI

/// A panorama to look around: drag to turn, pinch to zoom, or use the arrow keys.
struct PanoramaView: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	let image: CGImage
	let band: PanoramaBand
	let name: String

	/// Where it's looking, in degrees. Yaw keeps counting past a full turn, so it never spins back.
	@State private var yaw = 0.0
	@State private var pitch = 0.0
	@State private var fieldOfView = 40.0
	@State private var dragStart: (yaw: Double, pitch: Double)?
	@State private var zoomStart: Double?

	/// The whole height of the panorama, down to a close look.
	private var zoomRange: ClosedRange<Double> { min(18, band.height) ... band.height }

	var body: some View {
		GeometryReader { proxy in
			PanoramaCanvas(image: image, band: band, yaw: yaw, pitch: pitch, fieldOfView: fieldOfView)
				.contentShape(.rect)
				.gesture(drag(height: proxy.size.height).simultaneously(with: zoom))
		}
		.focusable()
		.focusEffectDisabled()
		.onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow]) { press in
			switch press.key {
				case .leftArrow: turn(by: -15)
				case .rightArrow: turn(by: 15)
				case .upArrow: turn(by: 0, tilt: 5)
				default: turn(by: 0, tilt: -5)
			}
			return .handled
		}
		.onAppear {
			fieldOfView = band.height * 0.9
			pitch = clamped(0, fieldOfView: fieldOfView)
		}
		.accessibilityElement()
		.accessibilityLabel("Panorama of \(name)")
		.accessibilityAddTraits(.isImage)
		.accessibilityAdjustableAction { direction in
			turn(by: direction == .increment ? 45 : -45)
		}
	}

	private func drag(height: CGFloat) -> some Gesture {
		DragGesture(minimumDistance: 1)
			.onChanged { value in
				let start = dragStart ?? (yaw, pitch)
				dragStart = start
				look(from: start, by: value.translation, height: height)
			}
			.onEnded { value in
				let start = dragStart ?? (yaw, pitch)
				dragStart = nil
				guard !reduceMotion else { return }
				// Carries on the way it was thrown, then settles.
				withAnimation(.smooth(duration: 0.9)) {
					look(from: start, by: value.predictedEndTranslation, height: height)
				}
			}
	}

	private var zoom: some Gesture {
		MagnifyGesture()
			.onChanged { value in
				let start = zoomStart ?? fieldOfView
				zoomStart = start
				fieldOfView = min(max(start / value.magnification, zoomRange.lowerBound), zoomRange.upperBound)
				pitch = clamped(pitch, fieldOfView: fieldOfView)
			}
			.onEnded { _ in zoomStart = nil }
	}

	/// The picture follows the finger, so dragging left looks right.
	private func look(from start: (yaw: Double, pitch: Double), by translation: CGSize, height: CGFloat) {
		let degreesPerPoint = fieldOfView / max(height, 1)
		yaw = start.yaw - translation.width * degreesPerPoint
		pitch = clamped(start.pitch + translation.height * degreesPerPoint, fieldOfView: fieldOfView)
	}

	private func turn(by degrees: Double, tilt: Double = 0) {
		withAnimation(reduceMotion ? nil : .smooth) {
			yaw += degrees
			pitch = clamped(pitch + tilt, fieldOfView: fieldOfView)
		}
	}

	/// Keeps the view inside what was recorded.
	private func clamped(_ pitch: Double, fieldOfView: Double) -> Double {
		let highest = band.up - fieldOfView / 2
		let lowest = fieldOfView / 2 - band.down
		return lowest > highest ? (lowest + highest) / 2 : min(max(pitch, lowest), highest)
	}
}

/// Draws the panorama from one direction, and animates between directions.
private struct PanoramaCanvas: View, Animatable {
	let image: CGImage
	let band: PanoramaBand
	var yaw: Double
	var pitch: Double
	var fieldOfView: Double

	var animatableData: AnimatablePair<Double, AnimatablePair<Double, Double>> {
		get { AnimatablePair(yaw, AnimatablePair(pitch, fieldOfView)) }
		set {
			yaw = newValue.first
			pitch = newValue.second.first
			fieldOfView = newValue.second.second
		}
	}

	var body: some View {
		let picture = Image(decorative: image, scale: 1)
		let angles = [yaw.truncatingRemainder(dividingBy: 360), pitch, fieldOfView, band.up, band.down].map { Float($0 * .pi / 180) }
		Rectangle()
			.fill(.black)
			.visualEffect { content, proxy in
				content.colorEffect(ShaderLibrary.panorama(
					.float2(proxy.size), .float(angles[0]), .float(angles[1]), .float(angles[2]), .float(angles[3]), .float(angles[4]),
					.image(picture)
				))
			}
	}
}
