import SwiftUI

/// Which Geekbench 6 measure a bar shows.
enum ScoreKind {
	case single, multi

	var title: String {
		switch self {
			case .single: String(localized: "Single-Core")
			case .multi: String(localized: "Multi-Core")
		}
	}

	var tint: Color {
		switch self {
			case .single: .accentColor
			case .multi: .indigo
		}
	}
}

extension Double {
	/// A score with thousands separators, such as "17,900".
	var scoreText: String { formatted(.number.precision(.fractionLength(0))) }
}

/// A capsule bar filled from the leading edge to `fraction` of its width, clamped to at least `minimumWidth`.
struct BarFillShape: Shape {
	var fraction: Double
	var minimumWidth: CGFloat

	var animatableData: Double {
		get { fraction }
		set { fraction = newValue }
	}

	func path(in rect: CGRect) -> Path {
		let clamped = min(max(fraction, 0), 1)
		let width = min(rect.width, max(minimumWidth, rect.width * clamped))
		let barRect = CGRect(x: rect.minX, y: rect.minY, width: width, height: rect.height)
		return Capsule().path(in: barRect)
	}
}

/// A score as a labelled bar. Bars of the same kind share one scale across the catalogue, so they line up
/// across chips, devices and screens.
struct ScoreBar: View {
	let kind: ScoreKind
	let value: Double
	/// The highest score in the catalogue for this kind.
	let maximum: Double
	@State private var isShown = false

	private var fraction: Double { maximum > 0 ? min(value / maximum, 1) : 0 }

	var body: some View {
		VStack(alignment: .leading, spacing: 4) {
			HStack(alignment: .firstTextBaseline) {
				Text(kind.title).foregroundStyle(.secondary)
				Spacer(minLength: 8)
				Text(value.scoreText).fontWeight(.semibold).monospacedDigit()
			}
			.font(.caption)
			Capsule()
				.fill(.quaternary)
				.frame(height: 8)
				.overlay {
					BarFillShape(fraction: isShown ? fraction : 0, minimumWidth: 8)
						.fill(kind.tint.gradient)
				}
		}
		.accessibilityElement(children: .ignore)
		.accessibilityLabel("\(kind.title) \(value.scoreText)")
		.onAppear {
			guard !isShown else { return }
			withAnimation(.smooth(duration: 0.7)) { isShown = true }
		}
	}
}
