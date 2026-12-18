import SwiftUI

/// A small capsule saying where a device is in its life, such as On Sale or Vintage.
struct StatusBadge: View {
	let status: LifecycleStatus

	var body: some View {
		Label(status.title, systemImage: status.symbol)
			.font(.footnote.weight(.semibold))
			.foregroundStyle(status.tint)
			.padding(.horizontal, 10)
			.padding(.vertical, 5)
			.background(status.tint.opacity(0.14), in: .capsule)
			.accessibilityElement(children: .ignore)
			.accessibilityLabel(status.title)
			.accessibilityHint(status.explanation)
			.help(status.explanation)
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
