#if os(macOS)
	import SwiftUI

	/// A sidebar section in a window of its own, opened by double-clicking it. It has two columns, the section's list and the
	/// page for what's picked, and no sidebar. It keeps its own pick, so it doesn't move the main window.
	struct SectionWindow: View {
		@Environment(\.catalogue) private var catalogue
		@State private var selection: Route?
		let destination: SidebarDestination

		var body: some View {
			if fillsWindow {
				NavigationStack {
					page
						.navigationDestination(for: Route.self, destination: { DestinationView(route: $0) })
				}
			} else {
				NavigationSplitView(columnVisibility: .constant(.doubleColumn)) {
					list
						.navigationSplitViewColumnWidth(min: 274, ideal: 340, max: 460)
				} detail: {
					NavigationStack {
						if let selection {
							DestinationView(route: selection)
								.navigationDestination(for: Route.self, destination: { DestinationView(route: $0) })
						} else {
							ContentUnavailableView("Select an Item", systemImage: "sidebar.left")
						}
					}
					.id(selection)
				}
				.navigationSplitViewStyle(.balanced)
				.toolbar(removing: .title)
			}
		}

		/// Events and Beta Timelines are one page each.
		private var fillsWindow: Bool {
			destination == .events || destination == .betas
		}

		@ViewBuilder private var page: some View {
			switch destination {
				case .betas: BetasView()
				default: EventsView()
			}
		}

		@ViewBuilder private var list: some View {
			switch destination {
				case let .category(category):
					CategoryList(category: category, selection: $selection)
				case .software:
					SoftwareView(selection: $selection)
				case .chips:
					ChipsView(selection: $selection)
				case let .accessory(kind):
					AccessoryCategoryView(kind: kind, selection: $selection)
				case let .collection(section):
					CollectionView(selection: $selection)
						.toolbarTitleView(section.title)
				case .more, .events, .betas:
					MoreView(selection: $selection)
			}
		}
	}

	/// The devices of one kind, with a search field of its own.
	private struct CategoryList: View {
		@Environment(\.catalogue) private var catalogue
		@State private var search = ""
		let category: DeviceCategory
		let selection: Binding<Route?>

		var body: some View {
			let all = catalogue.devices(in: category)
			let scores = DeviceSearch.scores(for: all, query: search, in: catalogue)
			let devices = scores.map { scores in
				all.filter { scores[$0.id] != nil }.sorted { (scores[$0.id] ?? 0) > (scores[$1.id] ?? 0) }
			} ?? all
			DeviceList(devices: devices, selection: selection)
				.searchable(text: $search, prompt: Text("Name, chip, year or model"))
				.toolbarTitleView(category.title)
		}
	}
#endif
