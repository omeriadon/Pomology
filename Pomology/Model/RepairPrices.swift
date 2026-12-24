import Foundation

/// The file in `Data/Repairs`: what Apple estimates it charges for each repair.
nonisolated struct RepairPrices: Decodable, Sendable {
	struct Item: Decodable, Sendable {
		let id: String
		let source: String
		let repairs: [RepairCosts.Repair]
	}

	/// The day every price was read.
	let checked: String
	let items: [Item]
	let sources: [String: Source]

	/// Each item with the page and day its prices come from.
	var costs: [RepairCosts] {
		items.map { RepairCosts(id: $0.id, repairs: $0.repairs, checked: checked, source: sources[$0.source]) }
	}
}

/// What Apple charges to fix one device or accessory.
nonisolated struct RepairCosts: Identifiable, Sendable {
	struct Repair: Decodable, Identifiable, Sendable {
		let title: String
		/// One price, or one for each version of the device when they differ.
		let prices: [Price]

		var id: String { title }

		/// The prices that apply in `region`. Versions that all cost the same there become one price with no title.
		func prices(in region: Region) -> [Price] {
			let listed = prices.filter { $0.isListed(in: region) }
			guard let first = listed.first, listed.count == prices.count else { return listed }
			let isSame = listed.allSatisfy { price in
				Plan.allCases.allSatisfy { price.cost(on: $0, in: region) == first.cost(on: $0, in: region) }
			}
			return isSame ? [Price(title: nil, outOfWarranty: first.outOfWarranty, appleCare: first.appleCare)] : listed
		}
	}

	struct Price: Decodable, Sendable {
		/// The version it's for, such as Wi-Fi + Cellular.
		let title: String?
		/// By currency code. A nil amount is a repair Apple only prices after inspecting the device.
		let outOfWarranty: [String: Double?]?
		let appleCare: [String: Double?]?

		func cost(on plan: Plan, in region: Region) -> Cost {
			let amounts = plan == .appleCare ? appleCare : outOfWarranty
			guard let amount = amounts?[region.currencyCode] else { return .notListed }
			return amount.map(Cost.amount) ?? .quoted
		}

		func isListed(in region: Region) -> Bool {
			Plan.allCases.contains { cost(on: $0, in: region) != .notListed }
		}
	}

	enum Plan: CaseIterable, Sendable {
		case outOfWarranty, appleCare
	}

	enum Cost: Hashable, Sendable {
		case amount(Double)
		/// Apple gives a price once it has inspected the device.
		case quoted
		case notListed
	}

	let id: String
	let repairs: [Repair]
	/// The day the prices were read.
	let checked: String
	let source: Source?

	func repairs(in region: Region) -> [Repair] {
		repairs.filter { !$0.prices(in: region).isEmpty }
	}

	/// The plans Apple gives any price for. Desktop Macs and displays only have AppleCare+ prices.
	func plans(in region: Region) -> [Plan] {
		Plan.allCases.filter { plan in
			repairs.contains { $0.prices.contains { $0.cost(on: plan, in: region) != .notListed } }
		}
	}

	/// Whether there's a figure to show, and not only repairs Apple would have to quote for.
	func hasPrices(in region: Region) -> Bool {
		repairs.contains { repair in
			repair.prices.contains { price in
				Plan.allCases.contains { if case .amount = price.cost(on: $0, in: region) { true } else { false } }
			}
		}
	}
}
