import SwiftUI

/// The list of utilities. On iPhone and iPad it's a page like any other. On the Mac it's the sidebar of the Utilities window.
struct UtilitiesView: View {
	var body: some View {
		List {
			ForEach(UtilityKind.allCases) { kind in
				RouteLink(route: .utility(kind)) {
					UtilityRow(kind: kind)
				}
			}
		}
		.scrollContentBackground(.hidden)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.toolbarTitleView("Utilities")
		.shareLinkToolbar(.utilities, title: "Utilities")
	}
}

struct UtilityRow: View {
	let kind: UtilityKind

	var body: some View {
		Label {
			VStack(alignment: .leading, spacing: 2) {
				Text(kind.title)
					.font(.headline)
				Text(kind.summary)
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.lineLimit(2)
			}
		} icon: {
			Image(systemName: kind.symbol)
				.foregroundStyle(Color.appAccent)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.contentShape(.rect)
		.padding(.vertical, 4)
	}
}

/// One utility's page.
struct UtilityView: View {
	let kind: UtilityKind

	var body: some View {
		content
			.scrollContentBackground(.hidden)
			.toolbarTitleView(kind.title, kind.symbol)
			.shareLinkToolbar(.utility(kind), title: kind.title)
		#if os(macOS)
			.navigationTitle(kind.title)
		#endif
	}

	@ViewBuilder private var content: some View {
		switch kind {
			case .identify: IdentifyView()
			case .specFinder: SpecFinderView()
			case .specHistory: SpecHistoryView()
			case .benchmarks: BenchmarksView()
			case .worksWith: WorksWithView()
			case .bandFit: BandFitView()
			case .chargerCheck: ChargerCheckView()
			case .actualSize: ActualSizeView()
			case .sizeCompare: SizeCompareView()
			case .externalDisplays: ExternalDisplaysView()
			case .colourBrowser: ColourBrowserView()
		}
	}
}

#if os(macOS)
	/// The Utilities window: the list of utilities on the left and the one picked on the right.
	struct UtilitiesWindow: View {
		@Environment(Browser.self) private var browser
		@State private var selection: UtilityKind? = .identify
		@State private var columns = NavigationSplitViewVisibility.all

		var body: some View {
			NavigationSplitView(columnVisibility: $columns) {
				List(UtilityKind.allCases, selection: $selection) { kind in
					UtilityRow(kind: kind)
						.tag(kind)
				}
				.navigationSplitViewColumnWidth(min: 260, ideal: 290, max: 360)
			} detail: {
				NavigationStack {
					if let selection {
						UtilityView(kind: selection)
							.id(selection)
							.navigationDestination(for: Route.self, destination: { DestinationView(route: $0) })
					} else {
						ContentUnavailableView("Choose a Utility", systemImage: "wrench.and.screwdriver")
					}
				}
			}
			// The menu bar picks its utility here, whether the window was already open or not.
			.onChange(of: browser.requestedUtility, initial: true) { _, requested in
				guard let requested else { return }
				selection = requested
				browser.requestedUtility = nil
			}
		}
	}
#endif
