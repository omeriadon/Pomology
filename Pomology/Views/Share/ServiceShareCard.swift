import SwiftUI

/// A subscription: its icon, then its name and what each plan costs.
struct ServiceShareCard: View {
	let service: Service
	let region: Region

	var body: some View {
		let plans = service.plans(in: region)
		ShowcaseShareCard(title: service.name, artShare: service.hasMark ? 0.4 : 0.2) {
			art
		} lines: {
			Text(service.tagline)
				.lineLimit(2)
				.padding(.bottom, 8)
			ForEach(plans.prefix(5)) { plan in
				Text(plans.count == 1 ? plan.priceText(in: region) : "\(plan.name): \(plan.priceText(in: region))")
			}
			if plans.count > 5 {
				Text("and \(plans.count - 5) more")
			}
		}
	}

	@ViewBuilder private var art: some View {
		if let picture = ShareCardArtwork(asset: service.icon)?.readyImage {
			Image(decorative: picture, scale: 1)
				.resizable()
				.scaledToFit()
				.padding(36)
		} else if let symbol = service.symbol {
			Image(anySymbol: symbol)
				.resizable()
				.scaledToFit()
				.foregroundStyle(.black)
				.padding(56)
		} else {
			Text(service.category.title)
				.font(.system(size: 24, weight: .bold, design: .monospaced))
				.foregroundStyle(.black)
		}
	}
}
