import Foundation

/// The small tools in Utilities. Each is backed by the catalogue and nothing else.
nonisolated enum UtilityKind: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
	case identify, specFinder, specHistory, benchmarks, worksWith, bandFit, watchStudio, chargerCheck, actualSize, sizeCompare, externalDisplays, colourBrowser

	var id: Self { self }

	var title: String {
		switch self {
			case .identify: "Identify"
			case .specFinder: "Spec Finder"
			case .specHistory: "Spec History"
			case .benchmarks: "Benchmarks"
			case .worksWith: "Works With"
			case .bandFit: "Band Fit"
			case .watchStudio: "Watch Studio"
			case .chargerCheck: "Charger Check"
			case .actualSize: "Actual Size"
			case .sizeCompare: "Size Compare"
			case .externalDisplays: "External Displays"
			case .colourBrowser: "Colour Browser"
		}
	}

	var symbol: String {
		switch self {
			case .identify: "magnifyingglass"
			case .specFinder: "slider.horizontal.3"
			case .specHistory: "chart.xyaxis.line"
			case .benchmarks: "speedometer"
			case .worksWith: "puzzlepiece.extension"
			case .bandFit: "applewatch"
			case .watchStudio: "applewatch.watchface"
			case .chargerCheck: "bolt.fill"
			case .actualSize: "ruler"
			case .sizeCompare: "square.on.square"
			case .externalDisplays: "display.2"
			case .colourBrowser: "paintpalette"
		}
	}

	/// One line for the list.
	var summary: String {
		switch self {
			case .identify: "Find a device from its model number or identifier."
			case .specFinder: "Set the specs you need and see which devices have them."
			case .specHistory: "Chart one spec across every generation of a product line."
			case .benchmarks: "Rank every iPhone, iPad and Mac by its Geekbench score, one version at a time."
			case .worksWith: "See which Pencils and keyboards fit, or which devices an accessory works with."
			case .bandFit: "See which bands fit a case size or an Apple Watch."
			case .watchStudio: "Pair an Apple Watch case and finish with a band."
			case .chargerCheck: "Find the adapter for the fastest charge, and the wireless options."
			case .actualSize: "Hold a device's outline up to your screen at true size."
			case .sizeCompare: "Lay two devices over each other at the same scale."
			case .externalDisplays: "How many displays a Mac or iPad drives, and how sharp."
			case .colourBrowser: "Browse every Apple finish by shade, and see which devices came in it."
		}
	}
}
