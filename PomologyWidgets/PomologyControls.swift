import AppIntents
import SwiftUI
import WidgetKit

/// Opens Pomology at a `pomology://` link. The app reads the link and shows the right screen.
private nonisolated func openLink(_ path: String) -> some IntentResult & OpensIntent {
	.result(opensIntent: OpenURLIntent(URL(string: "pomology://\(path)")!))
}

struct SearchPomologyIntent: AppIntent {
	static let title: LocalizedStringResource = "Search Pomology"
	static let openAppWhenRun = true

	func perform() async throws -> some IntentResult & OpensIntent { openLink("search") }
}

struct ComparePomologyIntent: AppIntent {
	static let title: LocalizedStringResource = "Compare Devices"
	static let openAppWhenRun = true

	func perform() async throws -> some IntentResult & OpensIntent { openLink("compare") }
}

struct IdentifyPomologyIntent: AppIntent {
	static let title: LocalizedStringResource = "Identify Device"
	static let openAppWhenRun = true

	func perform() async throws -> some IntentResult & OpensIntent { openLink("identify") }
}

struct SearchControl: ControlWidget {
	var body: some ControlWidgetConfiguration {
		StaticControlConfiguration(kind: "SearchPomologyControl") {
			ControlWidgetButton(action: SearchPomologyIntent()) {
				Label("Search Pomology", systemImage: "magnifyingglass")
			}
		}
		.displayName("Search Pomology")
		.description("Search every Apple device.")
	}
}

struct CompareControl: ControlWidget {
	var body: some ControlWidgetConfiguration {
		StaticControlConfiguration(kind: "ComparePomologyControl") {
			ControlWidgetButton(action: ComparePomologyIntent()) {
				Label("Compare", systemImage: "rectangle.split.2x1")
			}
		}
		.displayName("Compare")
		.description("Put devices side by side.")
	}
}

struct IdentifyControl: ControlWidget {
	var body: some ControlWidgetConfiguration {
		StaticControlConfiguration(kind: "IdentifyPomologyControl") {
			ControlWidgetButton(action: IdentifyPomologyIntent()) {
				Label("Identify Device", systemImage: "questionmark.viewfinder")
			}
		}
		.displayName("Identify Device")
		.description("Find a device from its model number.")
	}
}
