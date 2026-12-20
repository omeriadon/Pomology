import Haze
import SwiftUI

/// The device photo, which swaps to another finish when `finish` changes.
///
/// Two photos trade places. The hidden one takes the new finish, then they cross over, so a swap never replaces a view.
struct FinishPhoto: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@State private var photoA: Finish?
	@State private var photoB: Finish?
	@State private var showsA = true
	let device: Device
	let finish: Finish?

	init(device: Device, finish: Finish?) {
		self.device = device
		self.finish = finish
		_photoA = State(initialValue: finish)
		_photoB = State(initialValue: finish)
	}

	var body: some View {
		ZStack {
			layer(photoA, isVisible: showsA)
			layer(photoB, isVisible: !showsA)
		}
		.onChange(of: finish) { _, finish in
			if showsA {
				photoB = finish
			} else {
				photoA = finish
			}
			withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.42, dampingFraction: 0.62)) {
				showsA.toggle()
			}
		}
	}

	private func layer(_ finish: Finish?, isVisible: Bool) -> some View {
		DevicePhoto(device: device, finish: finish)
			.frame(maxWidth: .infinity, maxHeight: .infinity)
			.scaleEffect(isVisible || reduceMotion ? 1 : 0.88)
			.blur(radius: isVisible || reduceMotion ? 0 : 10)
			.opacity(isVisible ? 1 : 0)
			.accessibilityHidden(!isVisible)
	}
}

/// One finish, in a capsule of glass tinted to match it.
struct FinishCapsule: View {
	let finish: Finish
	let isSelected: Bool
	/// Takes all the width it's offered, for a grid.
	var fillsWidth = false
	let choose: () -> Void

	var body: some View {
		let tint = finish.tint
		Button(action: choose) {
			Text(finish.name)
				.font(.subheadline)
				.frame(maxWidth: fillsWidth ? .infinity : nil)
				.padding(.vertical, 10)
				.padding(.horizontal, fillsWidth ? 6 : 16)
				.foregroundStyle(tint.text)
				.contentShape(.capsule)
		}
		.buttonStyle(.plain)
		.glassEffect(.regular.tint(tint.colour).interactive(), in: .capsule)
		.overlay {
			Capsule()
				.strokeBorder(.primary, lineWidth: 3)
				.opacity(isSelected ? 1 : 0)
				.animation(.easeInOut(duration: 0.2), value: isSelected)
				.allowsHitTesting(false)
		}
		.accessibilityAddTraits(isSelected ? [.isSelected] : [])
	}
}

private extension Finish {
	/// A tint from the finish name. The catalogue has no colour values yet, so the name decides the colour here.
	var tint: (colour: Color, text: Color) {
		let name = name.lowercased()
		let table: [(word: String, colour: Color, lightText: Bool)] = [
			("black", Color(white: 0.32), true),
			("midnight", .indigo, true),
			("white", Color(white: 0.88), false),
			("silver", Color(white: 0.74), false),
			("starlight", Color(white: 0.8), false),
			("natural", Color(white: 0.62), false),
			("grey", .gray, false),
			("gray", .gray, false),
			("graphite", Color(white: 0.42), true),
			("ultramarine", .blue, true),
			("sky", .cyan, false),
			("blue", .blue, true),
			("teal", .teal, true),
			("mint", .mint, false),
			("sage", .green, true),
			("alpine", .green, true),
			("green", .green, true),
			("lavender", .purple, true),
			("purple", .purple, true),
			("indigo", .indigo, true),
			("pink", .pink, false),
			("rose", .pink, false),
			("coral", .orange, true),
			("orange", .orange, true),
			("desert", .orange, true),
			("gold", .yellow, false),
			("yellow", .yellow, false),
			("bronze", .brown, true),
			("red", .red, true),
		]
		for entry in table where name.contains(entry.word) {
			return (entry.colour, entry.lightText ? .white : .black)
		}
		return (.gray, .primary)
	}
}

/// The finishes that spill out under the photo on a device page, over a blur that softens the page below.
/// Goes over the whole page, and lets touches through to the photo.
struct FinishPicker: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	let isOpen: Bool
	let finishes: [Finish]
	let selectedID: String?
	/// Where the photo's white showcase ends, from the top of this view.
	let top: CGFloat
	let choose: (Finish) -> Void
	let close: () -> Void

	var body: some View {
		VStack(spacing: 0) {
			// Gives way when the window is too short for the finishes to fit under the showcase.
			Color.clear
				.frame(minHeight: 0, maxHeight: max(0, top))
				.layoutPriority(1)
				.allowsHitTesting(false)
			capsules
				.padding(.horizontal, 20)
				.padding(.vertical, 24)
				.fixedSize(horizontal: false, vertical: true)
				.frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
				.background {
					if isOpen {
						// Any touch outside the finishes puts them away.
						Color.clear
							.contentShape(.rect)
							.gesture(DragGesture(minimumDistance: 0).onChanged { _ in close() })
							.transition(EdgeBlurTransition())
							.ignoresSafeArea(edges: [.bottom, .horizontal])
							.accessibilityHidden(true)
					}
				}
		}
		.animation(.smooth(duration: 0.4), value: isOpen)
		.accessibilityAction(.escape, close)
	}

	private var capsules: some View {
		CentredFlow(spacing: 10) {
			ForEach(Array((isOpen ? finishes : []).enumerated()), id: \.element.id) { index, finish in
				FinishCapsule(finish: finish, isSelected: finish.id == selectedID) { choose(finish) }
					.transition(transition(at: index))
			}
		}
		.frame(maxWidth: 520)
	}

	/// Each one drops out from behind the photo just after the last, and they all leave together.
	private func transition(at index: Int) -> AnyTransition {
		if reduceMotion { return .opacity }
		return .asymmetric(
			insertion: .scale(scale: 0.4, anchor: .top)
				.combined(with: .offset(y: -50))
				.combined(with: .opacity)
				.animation(.spring(response: 0.45, dampingFraction: 0.6).delay(Double(index) * 0.035)),
			removal: .scale(scale: 0.8, anchor: .top)
				.combined(with: .offset(y: -24))
				.combined(with: .opacity)
				.animation(.smooth(duration: 0.22))
		)
	}
}

/// Brings the blur in by its strength, as a blur of what's behind can't be faded.
private struct EdgeBlurTransition: Transition {
	func body(content: Content, phase: TransitionPhase) -> some View {
		content.background { EdgeBlur(strength: phase.isIdentity ? 1 : 0).allowsHitTesting(false) }
	}
}

/// A blur that's strong for the top 40% and then fades, until it's gone 90% of the way down what's left.
private struct EdgeBlur: View, Animatable {
	private static let strongEnd: CGFloat = 0.4
	private static let fadeEnd = strongEnd + (1 - strongEnd) * 0.9

	var strength: CGFloat

	var animatableData: CGFloat {
		get { strength }
		set { strength = newValue }
	}

	var body: some View {
		HazeEffect(
			maskProvider: LinearGradientMaskProvider(
				startPoint: UnitPoint(x: 0.5, y: Self.strongEnd),
				endPoint: UnitPoint(x: 0.5, y: Self.fadeEnd),
				startOpacity: 1,
				endOpacity: 0
			),
			maxBlurRadius: 7 * max(0, strength),
			scale: 0.25
		)
	}
}

/// Rows of views at their own widths, each row centred.
private struct CentredFlow: Layout {
	let spacing: CGFloat

	private struct Row {
		var items: [(index: Int, size: CGSize)] = []
		var width: CGFloat = 0
		var height: CGFloat = 0
	}

	private func rows(of subviews: Subviews, in width: CGFloat) -> [Row] {
		var rows: [Row] = []
		for index in subviews.indices {
			var size = subviews[index].sizeThatFits(.unspecified)
			size.width = min(size.width, width)
			if rows.isEmpty || rows[rows.count - 1].width + spacing + size.width > width { rows.append(Row()) }
			let last = rows.count - 1
			rows[last].width += (rows[last].items.isEmpty ? 0 : spacing) + size.width
			rows[last].height = max(rows[last].height, size.height)
			rows[last].items.append((index, size))
		}
		return rows
	}

	func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
		let rows = rows(of: subviews, in: proposal.width ?? .infinity)
		return CGSize(
			width: proposal.width ?? rows.map(\.width).max() ?? 0,
			height: rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
		)
	}

	func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
		var y = bounds.minY
		for row in rows(of: subviews, in: bounds.width) {
			var x = bounds.midX - row.width / 2
			for (index, size) in row.items {
				subviews[index].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2), proposal: ProposedViewSize(size))
				x += size.width + spacing
			}
			y += row.height + spacing
		}
	}
}
