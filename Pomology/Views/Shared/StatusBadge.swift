import SwiftUI

/// A small capsule saying where a device is in its life, such as On Sale or Vintage.
struct StatusBadge: View {
	let status: LifecycleStatus

	var body: some View {
		TintedPill(title: status.title, symbol: status.symbol, tint: status.tint)
			.accessibilityElement(children: .ignore)
			.accessibilityLabel(status.title)
			.accessibilityHint(status.explanation)
			.help(status.explanation)
	}
}

/// A symbol and a few words in a capsule of their own colour.
struct TintedPill: View {
	let title: String
	let symbol: String
	let tint: Color

	var body: some View {
		Label(title, systemImage: symbol)
			.font(.footnote.weight(.semibold))
			.foregroundStyle(tint)
			.padding(.horizontal, 10)
			.padding(.vertical, 5)
			.background(tint.opacity(0.14), in: .capsule)
	}
}

extension LifecycleStatus {
	var tint: Color {
		switch self {
			case .comingSoon: .indigo
			case .onSale: .green
			case .refurbished: .teal
			case .supported: .blue
			case .noLongerUpdated: .orange
			case .vintage: .brown
			case .obsolete: .red
		}
	}
}
