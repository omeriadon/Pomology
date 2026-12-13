import SwiftUI

/// The same screens everywhere. The system chooses between a tab bar and a sidebar.
struct RootView: View {
	@Environment(Browser.self) private var browser

	var body: some View {
		@Bindable var browser = browser
		TabView(selection: $browser.tab) {
			Tab("Devices", systemImage: "iphone", value: .devices) {
				screen { DevicesView() }
			}
			Tab("Compare", systemImage: "square.split.2x1", value: .compare) {
				screen { CompareView() }
			}
			.badge(browser.comparedIDs.count)
			Tab("Parts", systemImage: "cpu", value: .parts) {
				screen { PartsView() }
			}
			Tab("Software", systemImage: "square.stack.3d.up", value: .software) {
				screen { SoftwareView() }
			}
			Tab("Bookmarks", systemImage: "bookmark", value: .bookmarks) {
				screen { BookmarksView() }
			}
		}
		.tabViewStyle(.sidebarAdaptable)
	}

	private func screen(@ViewBuilder content: () -> some View) -> some View {
		NavigationStack {
			content()
				.navigationDestination(for: Route.self, destination: { DestinationView(route: $0) })
		}
	}
}

struct DestinationView: View {
	@Environment(\.catalogue) private var catalogue
	let route: Route

	var body: some View {
		switch route {
		case .device(let id):
			if let device = catalogue.device(id) { DeviceView(device: device) } else { missing }
		case .part(let id):
			if let part = catalogue.parts[id] { PartView(part: part) } else { missing }
		case .system(let id):
			if let system = catalogue.system(id) { SystemView(system: system) } else { missing }
		}
	}

	private var missing: some View {
		ContentUnavailableView("Not in the Catalogue", systemImage: "questionmark")
	}
}
