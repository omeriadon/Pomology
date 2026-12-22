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

/// A symbol and a few words in a pill of their own colour: a capsule on one line, a rounded rectangle if it wraps.
struct TintedPill: View {
	let title: String
	let symbol: String
	let tint: Color
	@State private var singleLineHeight: CGFloat = 0

	var body: some View {
		Label(title, systemImage: symbol)
			.font(.footnote.weight(.semibold))
			.foregroundStyle(tint)
			.fixedSize(horizontal: false, vertical: true)
			.padding(.horizontal, 10)
			.padding(.vertical, 5)
			.background {
				Label("Ag", systemImage: symbol)
					.font(.footnote.weight(.semibold))
					.lineLimit(1)
					.padding(.vertical, 5)
					.hidden()
					.accessibilityHidden(true)
					.onGeometryChange(for: CGFloat.self, of: \.size.height) { singleLineHeight = $0 }
			}
			.background(
				tint.opacity(0.14),
				in: .rect(cornerRadius: singleLineHeight > 0 ? singleLineHeight / 2 : 14, style: .continuous)
			)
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
