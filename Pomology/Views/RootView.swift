import SwiftData
import SwiftUI

/// The same screens everywhere. Adapts to window size between a sidebar layout and a tab bar.
struct RootView: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.modelContext) private var modelContext
	@Environment(Browser.self) private var browser

	var body: some View {
		@Bindable var browser = browser
		GeometryReader { proxy in
			let isWide = proxy.size.width >= 700 && proxy.size.height >= 500
			Group {
				if isWide {
					NavigationSplitView {
						List(selection: $browser.sidebarSelection) {
							Section("Devices") {
								ForEach(DeviceCategory.allCases) { category in
									Label(category.title, systemImage: category.symbol)
										.tag(SidebarDestination.category(category))
								}
							}
							Section("Catalogue") {
								Label("Software", systemImage: "square.stack.3d.up")
									.tag(SidebarDestination.software)
								Label("Chips", systemImage: "cpu")
									.tag(SidebarDestination.chips)
								Label("Accessories", systemImage: "puzzlepiece")
									.tag(SidebarDestination.accessories)
							}
							Section("Library") {
								Label("Collection", systemImage: "rectangle.stack")
									.tag(SidebarDestination.collection)
							}
							Section("More") {
								Label("Settings", systemImage: "gearshape")
									.tag(SidebarDestination.settings)
								Label("About", systemImage: "info.circle")
									.tag(SidebarDestination.about)
							}
						}
						.scrollEdgeEffectStyle(.soft, for: .all)
						.navigationTitle("Pomology")
					} detail: {
						screen {
							switch browser.sidebarSelection ?? .category(.iphone) {
							case .category(let category):
								DevicesView(category: category)
									.id(category)
							case .software:
								SoftwareView()
							case .chips:
								ChipsView()
							case .accessories:
								AccessoriesView()
							case .collection:
								CollectionView()
							case .settings:
								SettingsView()
							case .about:
								AboutView()
							}
						}
					}
				} else {
					TabView(selection: $browser.tab) {
						Tab("Devices", systemImage: CurrentDevice.symbol(in: catalogue), value: .devices) {
							screen { DeviceCategoriesView() }
						}
						Tab("Software", systemImage: "square.stack.3d.up", value: .software) {
							screen { SoftwareView() }
						}
						Tab("Collection", systemImage: "rectangle.stack", value: .collection) {
							screen { CollectionView() }
						}
						Tab("More", systemImage: "ellipsis", value: .more) {
							screen { MoreView() }
						}
					}
				}
			}
		}
		.task {
			CurrentDevice.ensureOwned(in: catalogue, context: modelContext)
		}
		.onChange(of: browser.sidebarSelection) { _, newValue in
			switch newValue {
			case .category: browser.tab = .devices
			case .software: browser.tab = .software
			case .collection: browser.tab = .collection
			case .chips, .accessories, .settings, .about: browser.tab = .more
			case nil: break
			}
		}
		.onChange(of: browser.tab) { _, newValue in
			switch newValue {
			case .devices:
				if case .category = browser.sidebarSelection { break }
				browser.sidebarSelection = .category(.iphone)
			case .software:
				browser.sidebarSelection = .software
			case .collection:
				browser.sidebarSelection = .collection
			case .more:
				switch browser.sidebarSelection {
				case .chips, .accessories, .settings, .about: break
				default: browser.sidebarSelection = .settings
				}
			}
		}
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
		case .category(let category):
			DevicesView(category: category)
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
