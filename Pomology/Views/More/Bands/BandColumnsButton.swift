import Defaults
import SwiftUI

/// Switches a band grid between fewer and more across. Shared by the list and every family page.
struct BandColumnsButton: View {
	@Default(.bandsDense) private var isDense

	var body: some View {
		Button {
			withAnimation(.easeInOut) {
				isDense.toggle()
			}
		} label: {
			VStack {
				Image(systemName: isDense ? "square.grid.2x2" : "square.grid.3x3")
					.id(isDense)
					.transition(.blurReplace)
			}
		}
		.accessibilityLabel(isDense ? "Show Fewer Across" : "Show More Across")
	}
}
