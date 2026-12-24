import SwiftUI

@MainActor
extension Part.Kind {
	/// The kind's picture, to size as the caller likes. Legacy machines use our own symbol, and every other kind its SF Symbol.
	var image: Image {
		switch self {
			case .legacy: Image(symbol)
			default: Image(systemName: symbol)
		}
	}

	/// The kind's picture for a menu.
	var menuImage: Image { image }

	/// The kind's picture for a label.
	var icon: some View { image }
}
