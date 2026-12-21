import SwiftUI

/// One interactive spec row inside `SpecVisibilityView`, dimming in place when hidden.
struct SpecVisibilityToggleRow: View {
	let label: String
	let valueText: Text
	let plainValue: String
	let isKnownValue: Bool
	let isVisible: Bool
	let action: () -> Void

	private var iconStyle: AnyShapeStyle {
		isVisible ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tertiary)
	}

	private var valueStyle: AnyShapeStyle {
		isKnownValue ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary)
	}

	private var accessibilityHintText: String {
		isVisible ? "Double-tap to hide this spec" : "Double-tap to show this spec"
	}

	var body: some View {
		Button(action: action) {
			rowContent
		}
		.buttonStyle(.plain)
		.accessibilityLabel("\(label), \(plainValue)")
		.accessibilityValue(isVisible ? "Shown" : "Hidden")
		.accessibilityHint(accessibilityHintText)
	}

	private var rowContent: some View {
		HStack(alignment: .firstTextBaseline, spacing: 12) {
			Image(systemName: isVisible ? "eye.fill" : "eye.slash")
				.imageScale(.small)
				.foregroundStyle(iconStyle)
				.frame(width: 20)
				.accessibilityHidden(true)

			Text(label)
				.foregroundStyle(.secondary)

			Spacer(minLength: 8)

			valueText
				.foregroundStyle(valueStyle)
				.multilineTextAlignment(.trailing)
		}
		.padding(.vertical, 9)
		.opacity(isVisible ? 1 : 0.38)
		.contentShape(.rect)
	}
}
