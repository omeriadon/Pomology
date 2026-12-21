import SwiftUI

struct PomologyTitle: View {
	var body: some View {
		Text("Pomology")
			.font(.custom("LibreCaslonText-Bold", size: 28, relativeTo: .title))
			.minimumScaleFactor(0.7)
			// The window's monospaced design would otherwise swap the custom font for SF Mono.
			.fontDesign(nil)
			.padding(.top, 4)
			.padding(.bottom, 4)
	}
}
