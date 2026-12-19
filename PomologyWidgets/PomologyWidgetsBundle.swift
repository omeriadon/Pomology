import SwiftUI
import WidgetKit

@main
struct PomologyWidgetsBundle: WidgetBundle {
	var body: some Widget {
		NextEventWidget()
		BetasWidget()
		SearchControl()
		CompareControl()
		IdentifyControl()
		#if os(iOS)
			EventLiveActivity()
		#endif
	}
}
