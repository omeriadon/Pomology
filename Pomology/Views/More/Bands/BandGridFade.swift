import Defaults
import SwiftUI

/// Gives its content the columns to use: 4 or 5 on the Mac, and on iOS 3 or 4 where there's room, else 2 or 3.
/// The list beside the sidebar always has 3 on the Mac and 2 on iOS.
///
/// Switching fades the content out, changes the count while it's invisible, then fades it back in, so cells never move.
struct BandGridFade<Content: View>: View {
	@Environment(\.isWideWindow) private var isWideWindow
	@Default(.bandsDense) private var isDense
	@State private var showsDense = Defaults[.bandsDense]
	@State private var hasRoom = false
	@State private var opacity = 1.0
	let isColumn: Bool
	let content: ([GridItem]) -> Content

	init(isColumn: Bool = false, @ViewBuilder content: @escaping ([GridItem]) -> Content) {
		self.isColumn = isColumn
		self.content = content
	}

	private var count: Int {
		#if os(macOS)
			if isColumn { return 3 }
			return showsDense ? 5 : 4
		#else
			if isColumn { return 2 }
			let fewest = isWideWindow || hasRoom ? 3 : 2
			return showsDense ? fewest + 1 : fewest
		#endif
	}

	var body: some View {
		content(Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .top), count: count))
			.opacity(opacity)
			// A narrow window's page is the whole window, such as a wide iPhone on its side.
			.onGeometryChange(for: Bool.self) { $0.size.width >= 600 } action: { hasRoom = $0 }
			.onChange(of: isDense) { _, new in
				// The list beside the sidebar keeps its count, so it has nothing to fade for.
				guard !isColumn else {
					showsDense = new
					return
				}
				withAnimation(.easeOut(duration: 0.15)) { opacity = 0 }
				Task {
					try? await Task.sleep(for: .milliseconds(160))
					showsDense = new
					withAnimation(.easeIn(duration: 0.2)) { opacity = 1 }
				}
			}
	}
}

extension EnvironmentValues {
	/// Whether the window is wide enough for the split view.
	@Entry var isWideWindow = false
}
