import SwiftUI
#if os(iOS)
	import UIKit
#else
	import AppKit
#endif

/// Puts a link on the clipboard, on iPhone, iPad and Mac alike.
enum Pasteboard {
	static func copy(_ url: URL) {
		#if os(iOS)
			UIPasteboard.general.url = url
		#else
			NSPasteboard.general.clearContents()
			NSPasteboard.general.setString(url.absoluteString, forType: .string)
		#endif
	}
}
