import SwiftUI

#if os(macOS)
	/// "About Pomology" in the app menu, in place of the system's panel.
	struct AboutCommand: View {
		@Environment(\.openWindow) private var openWindow

		var body: some View {
			Button("About Pomology") { openWindow(id: "about") }
		}
	}
#endif
