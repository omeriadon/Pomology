import Foundation

/// One of Apple's subscriptions, its plans and what each plan includes, from `Data/Services`.
/// Values are Australian, and `us` holds what differs in the United States.
nonisolated struct Service: Decodable, Hashable, Identifiable, Sendable {
	/// The headings of the list, in the order they're shown.
	enum Category: String, Decodable, CaseIterable, Hashable, Identifiable, Sendable {
		case entertainment, storage, bundle, creative, cover, developer
		/// A category added after this version of the app.
		case other

		var id: Self { self }

		init(from decoder: any Decoder) throws {
			self = try Category(rawValue: decoder.singleValueContainer().decode(String.self)) ?? .other
		}

		var title: String {
			switch self {
				case .entertainment: String(localized: "Entertainment")
				case .storage: String(localized: "Storage")
				case .bundle: String(localized: "Bundles")
				case .creative: String(localized: "Creative")
				case .cover: String(localized: "AppleCare")
				case .developer: String(localized: "Developer")
				case .other: String(localized: "Other")
			}
		}
	}

	/// How often a price is paid. In order of preference for the one shown first.
	enum Period: String, Decodable, CaseIterable, Hashable, Sendable {
		case month, year, twoYears, once
		/// A period added after this version of the app.
		case other

		init(from decoder: any Decoder) throws {
			self = try Period(rawValue: decoder.singleValueContainer().decode(String.self)) ?? .other
		}
	}

	struct Price: Decodable, Hashable, Sendable {
		let period: Period
		/// Tells apart several prices of one plan, such as a device.
		let label: String?
		/// True when this is the lowest of a range.
		let from: Bool?
		/// By currency code. A currency that's left out isn't sold there, and nil is unknown.
		let amounts: [String: Double?]
		let note: String?

		func isSold(in region: Region) -> Bool { amounts.index(forKey: region.currencyCode) != nil }
		func amount(in region: Region) -> Double? { amounts[region.currencyCode] ?? nil }

		/// Such as "From A$12.99 a month".
		func text(in region: Region, isFrom: Bool? = nil) -> String {
			guard let amount = amount(in: region) else { return String(localized: "Price unknown") }
			guard amount != 0 else { return String(localized: "Free") }
			let money = region.currencyPrefix + amount.formatted(.number.precision(.fractionLength(amount == amount.rounded() ? 0 : 2)))
			let paid = switch period {
				case .month: String(localized: "\(money) a month")
				case .year: String(localized: "\(money) a year")
				case .twoYears: String(localized: "\(money) for two years")
				case .once: String(localized: "\(money) once")
				case .other: money
			}
			return isFrom ?? (from == true) ? String(localized: "From \(paid)") : paid
		}
	}

	struct Plan: Decodable, Hashable, Identifiable, Sendable {
		let id: String
		let name: String
		let summary: String?
		/// Where it's sold. Nil when it's both.
		let regions: [String]?
		let prices: [Price]

		func prices(in region: Region) -> [Price] {
			regions?.contains(region.storeCode) == false ? [] : prices.filter { $0.isSold(in: region) }
		}

		func isSold(in region: Region) -> Bool { !prices(in: region).isEmpty }

		/// The one price that stands for the plan: the lowest of the most usual period, and whether others are higher.
		func mainPrice(in region: Region) -> (price: Price, isFrom: Bool)? {
			let sold = prices(in: region)
			for period in Period.allCases {
				let known = sold.filter { $0.period == period && $0.amount(in: region) != nil }
				guard let lowest = known.min(by: { $0.amount(in: region)! < $1.amount(in: region)! }) else { continue }
				return (lowest, lowest.from == true || Set(known.compactMap { $0.amount(in: region) }).count > 1)
			}
			return sold.first.map { ($0, $0.from == true) }
		}

		func priceText(in region: Region) -> String {
			guard let main = mainPrice(in: region) else { return String(localized: "Not sold in \(region.title)") }
			return main.price.text(in: region, isFrom: main.isFrom)
		}
	}

	/// What a plan has of one feature.
	enum Value: Decodable, Hashable, Sendable {
		case included(Bool)
		case level(String)
		case unknown

		init(from decoder: any Decoder) throws {
			let container = try decoder.singleValueContainer()
			if container.decodeNil() {
				self = .unknown
			} else if let included = try? container.decode(Bool.self) {
				self = .included(included)
			} else {
				self = try .level(container.decode(String.self))
			}
		}
	}

	struct Feature: Decodable, Hashable, Identifiable, Sendable {
		struct Differences: Decodable, Hashable, Sendable {
			let values: [String: Value]
			let note: String?
		}

		let id: String
		let label: String
		let symbol: String?
		/// The asset name of a real icon, shown instead of the symbol.
		let icon: String?
		let detail: String?
		let values: [String: Value]
		let note: String?
		let us: Differences?

		func value(for plan: Plan, in region: Region) -> Value {
			let values = region == .unitedStates ? us?.values ?? values : values
			return values[plan.id] ?? .unknown
		}

		func note(in region: Region) -> String? {
			region == .unitedStates && us != nil ? us?.note : note
		}
	}

	struct Group: Decodable, Hashable, Identifiable, Sendable {
		let id: String
		let title: String
		let symbol: String?
		let features: [Feature]
	}

	/// What differs in the United States for the whole service.
	struct Differences: Decodable, Hashable, Sendable {
		let notes: [String]
	}

	let id: String
	let name: String
	let symbol: String?
	/// The asset name of its real icon, shown instead of the symbol.
	let icon: String?
	let category: Category
	let order: Int
	let tagline: String
	let summary: String
	let launched: String?
	let regions: [String]?
	let trial: String?
	/// The Australian ones. Ask `notes(in:)` instead.
	let notes: [String]?
	let us: Differences?
	let plans: [Plan]
	let groups: [Group]
	let pricesChecked: String
	let sources: [String: Source]

	func isSold(in region: Region) -> Bool {
		regions?.contains(region.storeCode) != false && plans.contains { $0.isSold(in: region) }
	}

	func notes(in region: Region) -> [String] {
		(region == .unitedStates ? us?.notes : nil) ?? notes ?? []
	}

	/// The plans to show: those sold here, or all of them when none are, so the page still says what it is.
	func plans(in region: Region) -> [Plan] {
		let sold = plans.filter { $0.isSold(in: region) }
		return sold.isEmpty ? plans : sold
	}

	/// The least it costs here, for the list.
	func startingPrice(in region: Region) -> String {
		guard isSold(in: region) else { return String(localized: "Not sold in \(region.title)") }
		let mains = plans.compactMap { $0.mainPrice(in: region) }
		let paid = mains.filter { $0.price.amount(in: region) != 0 }
		let hasFree = paid.count < mains.count
		let cheapest = Period.allCases.lazy.compactMap { period in
			paid.filter { $0.price.period == period && $0.price.amount(in: region) != nil }
				.min { $0.price.amount(in: region)! < $1.price.amount(in: region)! }
		}.first
		guard let cheapest else {
			return paid.first?.price.text(in: region) ?? String(localized: "Free")
		}
		let text = cheapest.price.text(in: region, isFrom: cheapest.isFrom || paid.count > 1)
		return hasFree ? String(localized: "Free plan · \(text)") : text
	}
}

nonisolated extension Region {
	/// How the data names it in a list of where something's sold.
	var storeCode: String {
		switch self {
			case .australia: "AU"
			case .unitedStates: "US"
		}
	}
}
