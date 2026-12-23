import SwiftUI

/// What a badge on the chart shows. The chart has no legend, so most are only described.
struct BandBadge: Identifiable {
	let id: String
	let symbol: String
	let label: String
	var colour: Color?
	/// A picture from the asset catalogue. It takes the place of `symbol` when there is one.
	var asset: String?
	/// Short wordmark text, such as (RED). It takes the place of `symbol` when there is one.
	var text: String?
	/// Vertical stripes that fill the whole badge. Pride and Black Unity use them instead of a picture.
	var stripes: [Color]?

	/// Stripes badges fill the circle, so they're drawn bigger than a symbol.
	var isStriped: Bool { stripes != nil }

	var style: AnyShapeStyle {
		if let colour { AnyShapeStyle(colour) } else { AnyShapeStyle(.secondary) }
	}

	/// The badge's picture, in a square this big. Only text can be wider.
	@ViewBuilder
	func icon(side: CGFloat) -> some View {
		if let text {
			Text(text)
				.font(.system(size: 7, weight: .heavy))
				.fixedSize()
				.frame(minWidth: side, minHeight: side)
		} else if let stripes {
			HStack(spacing: 0) {
				ForEach(stripes.indices, id: \.self) { index in
					Rectangle().fill(stripes[index])
				}
			}
			.frame(width: side, height: side)
			.clipShape(.circle)
		} else if let asset {
			Image(asset)
				.resizable()
				.scaledToFit()
				.frame(width: side, height: side)
		} else {
			Image(systemName: symbol)
				.frame(width: side, height: side)
		}
	}

	@MainActor
	static func badges(for band: ChartBand) -> [BandBadge] {
		var result: [BandBadge] = []
		if band.carbonNeutral == true {
			result.append(BandBadge(id: "carbon-neutral", symbol: "leaf.fill", label: "Carbon neutral", asset: "Bands/Badges/carbon-neutral"))
		}
		if let award = band.award {
			result.append(BandBadge(id: "award", symbol: "rosette", label: award.replacing("/", with: " ")))
		}
		if band.hermesStoreOnly == true {
			result.append(BandBadge(id: "hermes-store", symbol: "h.square", label: "Sold only by Hermès", asset: "Bands/Badges/hermes-logo"))
		}
		if band.name.contains("Black Unity") {
			result.append(BandBadge(id: "black-unity", symbol: "circle", label: "Black Unity", stripes: BandBadge.blackUnityStripes))
		}
		if band.name.contains("Pride Edition"), !band.symbols.contains("pride-circle") {
			result.append(BandBadge(id: "pride", symbol: "rainbow", label: "Pride", stripes: BandBadge.prideStripes))
		}
		for symbol in band.symbols where !hiddenSymbols.contains(symbol) {
			var item = badge(symbol)
			if symbol == "pride-circle" {
				item.stripes = BandBadge.prideStripes
			}
			result.append(item)
		}
		return result
	}

	/// Marks the chart shows whose meaning isn't known. They stay in the data but aren't shown.
	static let hiddenSymbols: Set<String> = ["star", "circled-plus", "squiggle", "watch-outline", "watch-outline-with-clock", "watch-outline-with-extra-strap", "watch-outline-with-extra-strap-and-clock"]

	/// The three Black Unity colours, left to right.
	static let blackUnityStripes: [Color] = [Color(red: 0.87, green: 0.07, blue: 0.13), .black, Color(red: 0.0, green: 0.62, blue: 0.28)]

	/// Five of the Pride flag's colours, left to right. The badge has no room for the sixth.
	static let prideStripes: [Color] = [.red, .orange, .yellow, .green, .blue]

	private static func badge(_ name: String) -> BandBadge {
		if name == "product-red" {
			return BandBadge(id: name, symbol: "", label: "(PRODUCT)RED", colour: .red, text: "(RED)")
		}
		let (symbol, label, asset): (String, String, String?) = switch name {
			case "pride-circle": ("rainbow", "Pride", nil)
			case "activity-rings": ("circle.circle", "Activity rings", "Bands/Badges/activity-rings")
			case "nike-swoosh": ("shoe", "Nike Swoosh", nil)
			case "nikelab": ("testtube.2", "NikeLab", nil)
			case "hermes-logo": ("h.square", "Hermès logo", "Bands/Badges/hermes-logo")
			case "apple-watch-edition-series-2": ("applewatch", "Apple Watch Edition Series 2", nil)
			case "apple-watch-edition-series-3": ("applewatch", "Apple Watch Edition Series 3", nil)
			case "apple-watch-edition-series-5": ("applewatch", "Apple Watch Edition Series 5", nil)
			case "star": ("star.fill", "Marked with a star", nil)
			case "circled-plus": ("plus.circle", "Marked with a plus in a circle", nil)
			case "squiggle": ("scribble", "Marked with a squiggle", nil)
			case "watch-outline": ("applewatch", "Marked with a watch", nil)
			case "watch-outline-with-clock": ("applewatch.watchface", "Marked with a watch and clock", nil)
			case "watch-outline-with-extra-strap": ("applewatch.side.right", "Marked with a watch and extra strap", nil)
			case "watch-outline-with-extra-strap-and-clock": ("clock.arrow.circlepath", "Marked with a watch, extra strap and clock", nil)
			default: ("questionmark.circle", name, nil)
		}
		return BandBadge(id: name, symbol: symbol, label: label, asset: asset)
	}
}
