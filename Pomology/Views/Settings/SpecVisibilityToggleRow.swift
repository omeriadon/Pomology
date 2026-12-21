import SwiftUI

/// One interactive spec row inside `SpecVisibilityView`, dimming in place when hidden.
struct SpecVisibilityToggleRow: View {
	let label: String
	let valueText: Text
	let plainValue: String
	let isKnownValue: Bool
	let isVisible: Bool
	let isCustomised: Bool
	let action: () -> Void

	private var iconStyle: AnyShapeStyle {
		if isCustomised {
			return AnyShapeStyle(Color.appAccent)
		}
		return isVisible ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tertiary)
	}

	private var valueStyle: AnyShapeStyle {
		isKnownValue ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary)
	}

	private var accessibilityValueText: String {
		switch (isVisible, isCustomised) {
			case (true, true): "Shown, custom"
			case (true, false): "Shown"
			case (false, true): "Hidden, custom"
			case (false, false): "Hidden"
		}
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
		.accessibilityValue(accessibilityValueText)
		.accessibilityHint(accessibilityHintText)
	}

	private var rowContent: some View {
		HStack(alignment: .firstTextBaseline, spacing: 12) {
			Image(systemName: isVisible ? "eye.fill" : "eye.slash")
				.font(.subheadline)
				.foregroundStyle(iconStyle)
				.frame(width: 20)
				.accessibilityHidden(true)

			labelColumn

			Spacer(minLength: 8)

			valueText
				.foregroundStyle(valueStyle)
				.multilineTextAlignment(.trailing)
		}
		.padding(.vertical, 9)
		.opacity(isVisible ? 1 : 0.38)
		.contentShape(.rect)
	}

	private var labelColumn: some View {
		HStack(alignment: .firstTextBaseline, spacing: 6) {
			Text(label)
				.foregroundStyle(.secondary)
			if isCustomised {
				Text("Custom")
					.font(.caption2.weight(.semibold))
					.padding(.horizontal, 6)
					.padding(.vertical, 2)
					.background(Color.appAccent.opacity(0.15), in: .capsule)
					.foregroundStyle(Color.appAccent)
			}
		}
	}
}
