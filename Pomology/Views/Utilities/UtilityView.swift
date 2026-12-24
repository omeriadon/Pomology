import SwiftUI

/// One utility's page.
struct UtilityView: View {
	let kind: UtilityKind

	var body: some View {
		UtilityContent(kind: kind)
			.scrollContentBackground(.hidden)
			.toolbarTitleView(kind.title, kind.symbol)
			.shareCardToolbar(.utility(kind), title: kind.title) {
				UtilityShareCard(kind: kind)
			}
		#if os(macOS)
			.navigationTitle(kind.title)
		#endif
	}
}

private struct UtilityContent: View {
	let kind: UtilityKind

	var body: some View {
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
			case .repairCosts: RepairCostsView()
			case .colourBrowser: ColourBrowserView()
		}
	}
}
