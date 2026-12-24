import Foundation

/// The small tools in Utilities. Each is backed by the catalogue and nothing else.
nonisolated enum UtilityKind: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
	case identify, specFinder, specHistory, benchmarks, worksWith, bandFit, chargerCheck, actualSize, sizeCompare, externalDisplays, repairCosts, colourBrowser

	var id: Self { self }

	var title: String {
		switch self {
			case .identify: String(localized: "Identify")
			case .specFinder: String(localized: "Spec Finder")
			case .specHistory: String(localized: "Spec History")
			case .benchmarks: String(localized: "Benchmarks")
			case .worksWith: String(localized: "Works With")
			case .bandFit: String(localized: "Band Fit")
			case .chargerCheck: String(localized: "Charger Check")
			case .actualSize: String(localized: "Actual Size")
			case .sizeCompare: String(localized: "Size Compare")
			case .externalDisplays: String(localized: "External Displays")
			case .repairCosts: String(localized: "Repair Costs")
			case .colourBrowser: String(localized: "Colour Browser")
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
			case .chargerCheck: "bolt.fill"
			case .actualSize: "ruler"
			case .sizeCompare: "square.on.square"
			case .externalDisplays: "display.2"
			case .repairCosts: "wrench.and.screwdriver"
			case .colourBrowser: "paintpalette"
		}
	}

	/// One line for the list.
	var summary: String {
		switch self {
			case .identify: "Find a device from its model number or identifier."
			case .specFinder: "Set the specs you need and see which devices have them."
			case .specHistory: "Chart one spec across every generation of a product line."
			case .benchmarks: "Rank every iPhone, iPad and Mac on one scale, or by Geekbench version."
			case .worksWith: "See which Pencils and keyboards fit, or which devices an accessory works with."
			case .bandFit: "See which bands fit a case size or an Apple Watch."
			case .chargerCheck: "Find the adapter for the fastest charge, and the wireless options."
			case .actualSize: "Hold a device's outline up to your screen at true size."
			case .sizeCompare: "Lay two devices over each other at the same scale."
			case .externalDisplays: "How many displays a Mac or iPad drives, and how sharp."
			case .repairCosts: "See what Apple charges for each repair, with and without AppleCare+."
			case .colourBrowser: "Browse every Apple finish by shade, and see which devices came in it."
		}
	}
}
