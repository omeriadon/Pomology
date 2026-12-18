import Foundation

/// The small tools in Utilities. Each is backed by the catalogue and nothing else.
nonisolated enum UtilityKind: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
	case identify, worksWith, bandFit, chargerCheck, actualSize, sizeCompare, retinaDistance, externalDisplays, priceThenAndNow

	var id: Self { self }

	var title: String {
		switch self {
			case .identify: "Identify"
			case .worksWith: "Works With"
			case .bandFit: "Band Fit"
			case .chargerCheck: "Charger Check"
			case .actualSize: "Actual Size"
			case .sizeCompare: "Size Compare"
			case .retinaDistance: "Retina Distance"
			case .externalDisplays: "External Displays"
			case .priceThenAndNow: "Price Then and Now"
		}
	}

	var symbol: String {
		switch self {
			case .identify: "magnifyingglass"
			case .worksWith: "puzzlepiece.extension"
			case .bandFit: "applewatch"
			case .chargerCheck: "bolt.fill"
			case .actualSize: "ruler"
			case .sizeCompare: "square.on.square"
			case .retinaDistance: "eye"
			case .externalDisplays: "display.2"
			case .priceThenAndNow: "dollarsign.circle"
		}
	}

	/// One line for the list.
	var summary: String {
		switch self {
			case .identify: "Find a device from its model number or identifier."
			case .worksWith: "See which Pencils and keyboards fit, or which devices an accessory works with."
			case .bandFit: "See which bands fit a case size or an Apple Watch."
			case .chargerCheck: "Find the adapter for the fastest charge, and the wireless options."
			case .actualSize: "Hold a device's outline up to your screen at true size."
			case .sizeCompare: "Lay two devices over each other at the same scale."
			case .retinaDistance: "How far away a screen's pixels stop being visible."
			case .externalDisplays: "How many displays a Mac or iPad drives, and how sharp."
			case .priceThenAndNow: "A launch price in today's Australian dollars."
		}
	}
}
