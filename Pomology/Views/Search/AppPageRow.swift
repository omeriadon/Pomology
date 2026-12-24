import SwiftUI

/// A search result that goes to a place in the app.
struct AppPageRow: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.isWideWindow) private var isWideWindow
	@Environment(Browser.self) private var browser
	#if os(macOS)
		@Environment(\.openWindow) private var openWindow
		@Environment(\.openSettings) private var openSettings
	#endif
	let page: AppPage

	var body: some View {
		Button(action: open) {
			HubRow(title: page.title, detail: page.detail, roundsArt: false) { _ in
				switch page.icon {
					case let .symbol(name): Image(systemName: name)
					case let .tab(tab): tab.icon(in: catalogue)
					case let .kind(kind): kind.icon
				}
			}
			// A button gets no chevron of its own, so the row draws one in every window.
			.environment(\.replacesDetail, true)
		}
		.buttonStyle(.plain)
		.listRowInsets(.catalogueRow)
	}

	private func open() {
		#if os(macOS)
			// These have windows of their own on the Mac.
			switch page.destination {
				case .tab(.settings):
					openSettings()
				case .tab(.about):
					openWindow(id: "about")
				case .tab(.utilities):
					openWindow(id: "utilities")
				case let .utility(kind):
					browser.requestedUtility = kind
					openWindow(id: "utilities")
				case let .settings(screen):
					browser.requestedSettingsScreen = screen
					openSettings()
				case let .row(row):
					browser.requestedRow = row
					if let screen = row.screen {
						browser.requestedSettingsScreen = screen
						openSettings()
					} else {
						openWindow(id: "about")
					}
				default:
					browser.open(page.destination, in: catalogue, isWide: isWideWindow)
			}
		#else
			browser.open(page.destination, in: catalogue, isWide: isWideWindow)
		#endif
	}
}
