import SwiftUI

extension View {
	/// Lets a list's section headings scroll away with their rows, instead of floating over them. Mac only.
	func headersScroll() -> some View {
		#if os(macOS)
			background { ScrollingHeaders() }
		#else
			self
		#endif
	}
}

#if os(macOS)
	/// Turns off floating headings on the table the list is drawn with.
	private struct ScrollingHeaders: NSViewRepresentable {
		func makeNSView(context _: Context) -> NSView { NSView() }

		func updateNSView(_ view: NSView, context _: Context) {
			// The table isn't in the window yet while the list is first made.
			DispatchQueue.main.async { [weak view] in
				var ancestor = view?.superview
				while let current = ancestor {
					if let table = Self.table(in: current) {
						table.floatsGroupRows = false
						return
					}
					ancestor = current.superview
				}
			}
		}

		private static func table(in view: NSView) -> NSTableView? {
			if let table = view as? NSTableView { return table }
			for subview in view.subviews {
				if let table = table(in: subview) { return table }
			}
			return nil
		}
	}
#endif
