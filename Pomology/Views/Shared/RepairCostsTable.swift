import SwiftUI

/// What Apple charges for each repair, in full and with AppleCare+. A repair whose price depends on the version has a line for each.
struct RepairCostsTable: View {
	@ScaledMetric private var priceWidth: CGFloat = 88
	let costs: RepairCosts
	let region: Region

	var body: some View {
		let plans = costs.plans(in: region)
		let repairs = costs.repairs(in: region)
		VStack(alignment: .leading, spacing: 0) {
			HStack(alignment: .firstTextBaseline, spacing: 8) {
				Spacer(minLength: 0)
				ForEach(plans, id: \.self) { plan in
					column { Text(title(of: plan)) }
				}
			}
			.font(.footnote.weight(.semibold))
			.foregroundStyle(.secondary)
			.padding(.bottom, 4)
			.accessibilityHidden(true)
			ForEach(repairs) { repair in
				Divider()
				row(repair, plans: plans)
			}
			footer
		}
	}

	@ViewBuilder private func row(_ repair: RepairCosts.Repair, plans: [RepairCosts.Plan]) -> some View {
		let prices = repair.prices(in: region)
		VStack(alignment: .leading, spacing: 8) {
			if prices.count == 1, let price = prices.first, price.title == nil {
				line(repair.title, price: price, plans: plans)
			} else {
				Text(repair.title)
					.foregroundStyle(.secondary)
					.accessibilityHidden(true)
				ForEach(prices.indices, id: \.self) { index in
					line(prices[index].title ?? repair.title, price: prices[index], plans: plans, repair: repair.title)
						.font(.subheadline)
				}
			}
		}
		.padding(.vertical, 9)
	}

	private func line(_ title: String, price: RepairCosts.Price, plans: [RepairCosts.Plan], repair: String? = nil) -> some View {
		HStack(alignment: .firstTextBaseline, spacing: 8) {
			Text(title)
				.foregroundStyle(.secondary)
				.fixedSize(horizontal: false, vertical: true)
				.padding(.leading, repair == nil ? 0 : 12)
			Spacer(minLength: 0)
			ForEach(plans, id: \.self) { plan in
				let cost = price.cost(on: plan, in: region)
				column { Text(text(cost)) }
					.foregroundStyle(cost == .notListed ? .tertiary : .primary)
			}
		}
		.accessibilityElement(children: .ignore)
		.accessibilityLabel([repair, title].compactMap(\.self).joined(separator: ", "))
		.accessibilityValue(plans.map { "\(self.title(of: $0)) \(spoken(price.cost(on: $0, in: region)))" }.joined(separator: ", "))
	}

	private func column(@ViewBuilder content: () -> some View) -> some View {
		content()
			.lineLimit(1)
			// The column grows with the text size, so the text never has to shrink.
			.fixedSize()
			.frame(width: priceWidth, alignment: .trailing)
	}

	private var footer: some View {
		let checked = Text("Apple's estimates, checked \(CatalogueDates.title(costs.checked))")
		return Group {
			if let source = costs.source {
				Link(destination: source.url) {
					HStack(alignment: .firstTextBaseline, spacing: 4) {
						checked.multilineTextAlignment(.leading)
						Image(systemName: "arrow.up.right")
							.imageScale(.small)
							.accessibilityHidden(true)
					}
					.contentShape(.rect)
				}
				.buttonStyle(.plain)
			} else {
				checked
			}
		}
		.font(.footnote)
		.foregroundStyle(.secondary)
		.padding(.top, 8)
	}

	private func title(of plan: RepairCosts.Plan) -> String {
		switch plan {
			case .outOfWarranty: String(localized: "Full Price")
			case .appleCare: "AppleCare+"
		}
	}

	private func text(_ cost: RepairCosts.Cost) -> String {
		switch cost {
			case let .amount(amount):
				// Whole amounts have no cents, and the rest always have both digits.
				region.currencyPrefix + amount.formatted(.number.precision(.fractionLength(amount == amount.rounded() ? 0 : 2)))
			case .quoted: String(localized: "Quoted")
			case .notListed: "—"
		}
	}

	private func spoken(_ cost: RepairCosts.Cost) -> String {
		switch cost {
			case .amount: text(cost)
			case .quoted: String(localized: "Quoted after inspection")
			case .notListed: String(localized: "Not listed")
		}
	}
}

#if DEBUG
	private struct RepairCostsPreview: View {
		let ids: [String]
		var region = Region.australia

		var body: some View {
			let costs = (try? JSONDecoder().decode(RepairPrices.self, from: Data(Self.sample.utf8)))?.costs ?? []
			ScrollView {
				VStack(alignment: .leading, spacing: 40) {
					ForEach(ids, id: \.self) { id in
						if let item = costs.first(where: { $0.id == id }) {
							VStack(alignment: .leading, spacing: 14) {
								Label("Repair Costs", systemImage: "wrench.and.screwdriver").font(.title2.bold())
								RepairCostsTable(costs: item, region: region)
							}
						}
					}
				}
				.frame(maxWidth: 680, alignment: .leading)
				.padding(.leading, 20)
				.padding(.trailing, 50)
				.frame(maxWidth: .infinity)
			}
			.fontDesign(.monospaced)
		}

		/// Records copied from `Data/Repairs`, because a sandboxed preview can't read the repo.
		private static let sample = """
		{"checked": "2026-12-24", "sources": {"iphone": {"title": "iPhone Repair & Service", "publisher": "Apple", "url": "https://support.apple.com/en-au/iphone/repair", "checked": "2026-12-24"}, "watch": {"title": "Apple Watch Repair & Service", "publisher": "Apple", "url": "https://support.apple.com/en-au/watch/repair", "checked": "2026-12-24"}, "airpods": {"title": "AirPods Repair & Service", "publisher": "Apple", "url": "https://support.apple.com/en-au/airpods/repair", "checked": "2026-12-24"}, "homepod": {"title": "HomePod Repair & Service", "publisher": "Apple", "url": "https://support.apple.com/en-au/homepod/repair", "checked": "2026-12-24"}, "displays": {"title": "Apple Displays Repair & Service", "publisher": "Apple", "url": "https://support.apple.com/en-au/displays/repair", "checked": "2026-12-24"}, "mac-laptops": {"title": "Mac Laptops Repair & Service", "publisher": "Apple", "url": "https://support.apple.com/en-au/mac-laptops/repair", "checked": "2026-12-24"}}, "items": [
		{"id": "iphone-duo", "source": "iphone", "repairs": [{"title": "Battery", "prices": [{"outOfWarranty": {"AUD": 369, "USD": 229}, "appleCare": {"AUD": 0, "USD": 0}}]}, {"title": "Outer Display", "prices": [{"outOfWarranty": {"AUD": 645, "USD": 379}, "appleCare": {"AUD": 45, "USD": 29}}]}, {"title": "Inner Display", "prices": [{"outOfWarranty": {"AUD": 1749, "USD": 999}, "appleCare": {"AUD": 149, "USD": 99}}]}, {"title": "Cover Layer", "prices": [{"outOfWarranty": {"AUD": 79, "USD": 49}, "appleCare": {"AUD": 29, "USD": 19}}]}, {"title": "Back Glass", "prices": [{"outOfWarranty": {"AUD": 339, "USD": 199}, "appleCare": {"AUD": 45, "USD": 29}}]}, {"title": "Outer Display and Back Glass", "prices": [{"outOfWarranty": {"AUD": 869, "USD": 509}}]}, {"title": "Rear Camera", "prices": [{"outOfWarranty": {"AUD": 389, "USD": 229}}]}, {"title": "Other Damage", "prices": [{"outOfWarranty": {"AUD": 2619, "USD": 1499}, "appleCare": {"AUD": 149, "USD": 99}}]}, {"title": "Theft or Loss", "prices": [{"appleCare": {"AUD": 229, "USD": 149}}]}]},
		{"id": "apple-watch-series-12-42mm", "source": "watch", "repairs": [{"title": "Battery", "prices": [{"outOfWarranty": {"AUD": 169, "USD": 99}, "appleCare": {"AUD": 0, "USD": 0}}]}, {"title": "Other Damage", "prices": [{"title": "Aluminium, GPS", "outOfWarranty": {"AUD": 509, "USD": 299}, "appleCare": {"AUD": 99, "USD": 69}}, {"title": "Aluminium, GPS + Cellular", "outOfWarranty": {"AUD": 589, "USD": 349}, "appleCare": {"AUD": 99, "USD": 69}}, {"title": "Hermès", "outOfWarranty": {"AUD": 779, "USD": 449}, "appleCare": {"AUD": 119, "USD": 79}}, {"title": "Titanium", "outOfWarranty": {"AUD": 779, "USD": 449}, "appleCare": {"AUD": 99, "USD": 69}}, {"title": "Ceramic", "outOfWarranty": {"AUD": 999, "USD": 599}, "appleCare": {"AUD": 99, "USD": 69}}]}, {"title": "Theft or Loss", "prices": [{"appleCare": {"AUD": 179, "USD": 119}}]}]},
		{"id": "homepod-2nd-generation", "source": "homepod", "repairs": [{"title": "Other Damage", "prices": [{"outOfWarranty": {"AUD": 439, "USD": 279}, "appleCare": {"AUD": 55, "USD": 39}}]}]},
		{"id": "macbook-pro-14-inch-m6", "source": "mac-laptops", "repairs": [{"title": "Battery", "prices": [{"outOfWarranty": {"AUD": 399, "USD": 229}, "appleCare": {"AUD": 0, "USD": 0}}]}, {"title": "Screen", "prices": [{"appleCare": {"AUD": 149, "USD": 99}}]}, {"title": "Enclosure", "prices": [{"appleCare": {"AUD": 149, "USD": 99}}]}, {"title": "Other Damage", "prices": [{"outOfWarranty": {"AUD": null, "USD": null}, "appleCare": {"AUD": 429, "USD": 299}}]}]},
		{"id": "studio-display-2026", "source": "displays", "repairs": [{"title": "Screen", "prices": [{"appleCare": {"AUD": 149, "USD": 99}}]}, {"title": "Enclosure", "prices": [{"appleCare": {"AUD": 149, "USD": 99}}]}, {"title": "Other Damage", "prices": [{"appleCare": {"AUD": 429, "USD": 299}}]}]},
		{"id": "iphone-se-3rd-generation", "source": "iphone", "repairs": [{"title": "Battery", "prices": [{"outOfWarranty": {"AUD": 114.9, "USD": 69}, "appleCare": {"AUD": 0, "USD": 0}}]}, {"title": "Screen", "prices": [{"outOfWarranty": {"AUD": 235, "USD": 129}, "appleCare": {"AUD": 45, "USD": 29}}]}, {"title": "Other Damage", "prices": [{"outOfWarranty": {"AUD": 559, "USD": 329}, "appleCare": {"AUD": 149, "USD": 99}}]}, {"title": "Theft or Loss", "prices": [{"appleCare": {"AUD": 229, "USD": 149}}]}]},
		{"id": "iphone-18-pro-max", "source": "iphone", "repairs": [{"title": "Battery", "prices": [{"outOfWarranty": {"AUD": 209, "USD": 129}, "appleCare": {"AUD": 0, "USD": 0}}]}, {"title": "Screen", "prices": [{"outOfWarranty": {"AUD": 645, "USD": 379}, "appleCare": {"AUD": 45, "USD": 29}}]}, {"title": "Back Glass", "prices": [{"outOfWarranty": {"AUD": 269, "USD": 159}, "appleCare": {"AUD": 45, "USD": 29}}]}, {"title": "Screen and Back Glass", "prices": [{"outOfWarranty": {"AUD": 799, "USD": 469}}]}, {"title": "Rear Camera", "prices": [{"outOfWarranty": {"AUD": 419, "USD": 249}}]}, {"title": "Other Damage", "prices": [{"outOfWarranty": {"AUD": 1499, "USD": 899}, "appleCare": {"AUD": 149, "USD": 99}}]}, {"title": "Theft or Loss", "prices": [{"appleCare": {"AUD": 229, "USD": 149}}]}]},
		{"id": "airpods-1st-generation", "source": "airpods", "repairs": [{"title": "Battery", "prices": [{"outOfWarranty": {"USD": 49}, "appleCare": {"USD": 0}}]}, {"title": "Damaged AirPod", "prices": [{"outOfWarranty": {"USD": 69}}]}, {"title": "Damaged Case", "prices": [{"title": "Lightning Case", "outOfWarranty": {"USD": 59}}, {"title": "Wireless Case", "outOfWarranty": {"USD": 69}}]}, {"title": "Lost AirPod", "prices": [{"outOfWarranty": {"USD": 69}}]}, {"title": "Lost Case", "prices": [{"title": "Lightning Case", "outOfWarranty": {"USD": 59}}, {"title": "Wireless Case", "outOfWarranty": {"USD": 79}}]}, {"title": "Accidental Damage", "prices": [{"appleCare": {"USD": 29}}]}]}
		]}
		"""
	}

	#Preview("Phone", traits: .fixedLayout(width: 393, height: 1500)) {
		RepairCostsPreview(ids: ["iphone-duo", "apple-watch-series-12-42mm", "homepod-2nd-generation"]).preferredColorScheme(.light)
	}

	#Preview("Phone, dark", traits: .fixedLayout(width: 393, height: 1300)) {
		RepairCostsPreview(ids: ["macbook-pro-14-inch-m6", "studio-display-2026", "iphone-se-3rd-generation"]).preferredColorScheme(.dark)
	}

	#Preview("Mac, dark", traits: .fixedLayout(width: 1100, height: 1000)) {
		RepairCostsPreview(ids: ["iphone-18-pro-max", "airpods-1st-generation"], region: .unitedStates).preferredColorScheme(.dark)
	}
#endif
