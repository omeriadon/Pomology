import SwiftUI

struct SourceLink: View {
	let source: Source?

	var body: some View {
		if let source {
			Link(destination: source.url) { Label("Open Source", systemImage: "safari") }
		}
	}
}
