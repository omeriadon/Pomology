import SwiftUI

/// Skipped when its section hasn't changed, as most don't between one device and the next.
struct RailButton: View, Equatable {
	static let height: CGFloat = 34

	@Environment(\.colorScheme) private var windowScheme
	let section: DeviceView.Section
	let isCurrent: Bool
	let isOnWhite: Bool
	let jump: (String) -> Void

	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.section == rhs.section && lhs.isCurrent == rhs.isCurrent && lhs.isOnWhite == rhs.isOnWhite
	}

	var body: some View {
		let scheme: ColorScheme = isOnWhite ? .light : windowScheme
		Button {
			jump(section.id)
		} label: {
			Group {
				if section.isCustomSymbol {
					Image(custom: section.symbol)
				} else {
					Image(systemName: section.symbol)
				}
			}
			.font(.footnote)
			.fontWeight(isCurrent ? .semibold : .regular)
			.foregroundStyle(isCurrent ? AnyShapeStyle(scheme.ink) : AnyShapeStyle(.secondary))
			.environment(\.colorScheme, scheme)
			.frame(width: 44, height: Self.height)
			.contentShape(.rect)
		}
		.buttonStyle(.plain)
		.help(section.title)
		.accessibilityLabel(section.title)
		.accessibilityAddTraits(isCurrent ? .isSelected : [])
	}
}
