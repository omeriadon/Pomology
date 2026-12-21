#if os(iOS)
	import SwiftUI

	/// A round glass button with one symbol. Filled, it's solid with the symbol knocked out.
	struct PanelButton: View {
		static let size: CGFloat = 44

		let title: String
		let symbol: String
		let isFilled: Bool
		let action: () -> Void

		var body: some View {
			Button(action: action) {
				Image(systemName: symbol)
					.font(.system(size: 19, weight: .medium))
					.foregroundStyle(isFilled ? Color(uiColor: .systemBackground) : Color.primary)
					.frame(width: Self.size, height: Self.size)
					.contentShape(.circle)
			}
			.buttonStyle(StillButtonStyle())
			.glassEffect(isFilled ? .regular.tint(Color.primary).interactive() : .regular.interactive(), in: .circle)
			.accessibilityLabel(title)
		}
	}

	/// Keeps the label still while a finger is down.
	struct StillButtonStyle: ButtonStyle {
		func makeBody(configuration: Configuration) -> some View {
			configuration.label
		}
	}
#endif
