import SwiftUI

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
