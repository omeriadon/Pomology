import Defaults
import SwiftUI

/// One band's page.
struct BandDetail: View {
	let band: Band

	var body: some View {
		ScrollView {
			VStack(spacing: 18) {
				BandPhoto(asset: band.image)
					.aspectRatio(1, contentMode: .fit)
					.frame(maxWidth: 288)
				if let page = card?.page, !page.gallery.isEmpty {
					BandGalleryStrip(gallery: page.gallery, galleryAlt: page.galleryAlt)
				}
				VStack(spacing: 4) {
					Text(band.name)
						.font(.title.bold())
						.accessibilityAddTraits(.isHeader)
					if let subtitle = card?.subtitle {
						Text(subtitle).foregroundStyle(.secondary)
					}
				}
				.multilineTextAlignment(.center)

				BandDetailRows(band: band, card: card)
				BandDetailBadges(badges: card.map { BandBadge.badges(for: $0) } ?? [])
			}
			.frame(maxWidth: 480)
			.padding(20)
			.frame(maxWidth: .infinity)
		}
		.scrollIndicators(.visible)
		.returnsToTop(for: band.id)
		.toolbarTitleView(band.name)
		.toolbar {
			ToolbarItemGroup(placement: .primaryAction) {
				BandActions(band: band)
			}
		}
	}

	private var card: ChartBand? { band.card }
}

private struct BandGalleryStrip: View {
	let gallery: [URL]
	let galleryAlt: [String]

	var body: some View {
		ScrollView(.horizontal) {
			LazyHStack(spacing: 12) {
				ForEach(Array(gallery.enumerated()), id: \.element) { index, url in
					RemoteImage(url: url) {
						Image(systemName: "photo")
							.foregroundStyle(.secondary)
					}
					.frame(width: 120, height: 120)
					.background(.white)
					.clipShape(.rect(cornerRadius: 8, style: .continuous))
					.accessibilityLabel(altText(at: index))
				}
			}
		}
	}

	private func altText(at index: Int) -> String {
		galleryAlt.indices.contains(index) ? galleryAlt[index] : "Band gallery image"
	}
}

private struct BandDetailRows: View {
	@Default(.region) private var region
	let band: Band
	let card: ChartBand?

	var body: some View {
		VStack(spacing: 0) {
			row("Family", band.part.name)
			row("Released", card?.release)
			row("Model Numbers", card?.models?.joined(separator: "\n"))
			row("Case Sizes", card?.caseSizes.map(sizeText))
			if let page = card?.page {
				row("Fit", page.fit)
				row("Material", page.material)
				row("Price", card?.price(in: region))
				row("Status", page.discontinued == true ? "Discontinued" : nil)
				row("Description", page.description)
				row("Page Case Sizes", page.caseSizes.map(sizeText))
				// Localized name stays in the data but isn't shown.
				ForEach(page.additionalDetails.keys.filter { $0 != "Localized name" }.sorted(), id: \.self) { label in
					row(label, page.additionalDetails[label])
				}
			}
		}
	}

	@ViewBuilder private func row(_ label: String, _ value: String?) -> some View {
		if let value {
			HStack(alignment: .firstTextBaseline, spacing: 16) {
				Text(label).foregroundStyle(.secondary)
				Spacer(minLength: 0)
				Text(value)
					.multilineTextAlignment(.trailing)
					.textSelection(.enabled)
			}
			.padding(.vertical, 9)
			Divider()
		}
	}
}

private struct BandDetailBadges: View {
	let badges: [BandBadge]

	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			ForEach(badges) { badge in
				Label {
					Text(badge.label)
				} icon: {
					badge.icon(side: 18)
						.foregroundStyle(badge.style)
				}
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}

#if DEBUG
	/// Rows copied from `Data/Parts/Bands`, because a sandboxed preview can't read the repo.
	private struct BandPricePreview: View {
		var body: some View {
			VStack(alignment: .leading, spacing: 12) {
				ForEach(Self.bands) { band in
					ForEach(Region.allCases) { region in
						LabeledContent("\(band.name), \(region.title)", value: band.price(in: region) ?? "None")
					}
				}
			}
			.padding(20)
		}

		private static let bands = (try? JSONDecoder().decode([ChartBand].self, from: Data(sample.utf8))) ?? []
		private static let sample = """
		[
		{"id": "elderberry", "name": "Elderberry", "subtitle": null, "season": "Fall", "year": 2022, "models": ["MP753", "MP7Q3"], "sizeCount": null, "caseSizes": null, "symbols": [], "award": null, "dotColours": null, "carbonNeutral": null, "hermesStoreOnly": null, "image": "Devices/Watch/Bands/Chart/sport-band/elderberry", "storeFinish": null, "page": {"url": "https://bands.bandbreite.watch/sportband/elderberry", "name": "Elderberry", "family": "Sport Band", "gallery": [], "galleryAlt": [], "caseSizes": [41, 45], "introduced": "Fall/2022", "colorGroup": "Purple", "fit": "130–200mm/140–210mm", "material": "Fluoroelastomer", "price": "49 $", "description": null, "discontinued": true, "modelNumbers": {"41mm": "MP753 MP763/MP773", "45mm": "MP7Q3 MP7R3/MP7T3"}, "additionalDetails": {}}, "australianPrice": {"amount": 69, "url": "https://web.archive.org/web/20221003110030/https://www.apple.com/au/shop/watch/bands"}},
		{"id": "fauve", "name": "Fauve", "subtitle": "Barénia Leather", "season": "Fall", "year": 2021, "models": ["MKFV3"], "sizeCount": null, "caseSizes": [41], "symbols": [], "award": null, "dotColours": null, "carbonNeutral": null, "hermesStoreOnly": null, "image": "Devices/Watch/Bands/Chart/hermes-gourmette-double-tour/fauve", "storeFinish": null, "page": {"url": "https://bands.bandbreite.watch/hermesleather/fauve-gourmette", "name": "Fauve", "family": "Hermès Leather", "gallery": [], "galleryAlt": [], "caseSizes": [41], "introduced": "Fall/2021", "colorGroup": "Brown", "fit": "130–155mm", "material": "Barénia Leather", "price": "849 $", "description": null, "discontinued": true, "modelNumbers": {"41mm": "MKFV3"}, "additionalDetails": {}}, "australianPrice": {"amount": 1249, "url": "https://web.archive.org/web/20211012114607/https://www.apple.com/au/shop/watch/bands"}},
		{"id": "australia", "name": "Australia", "subtitle": "International Edition", "season": "Spring", "year": 2016, "models": ["MNXM2"], "sizeCount": null, "caseSizes": null, "symbols": ["star"], "award": null, "dotColours": null, "carbonNeutral": null, "hermesStoreOnly": null, "image": "Devices/Watch/Bands/Chart/woven-nylon/australia", "storeFinish": null, "page": {"url": "https://bands.bandbreite.watch/wovennylon/australia", "name": "Australia", "family": "Woven Nylon", "gallery": [], "galleryAlt": [], "caseSizes": [41, 45], "introduced": "Summer/2016", "colorGroup": "Mixed", "fit": "125–195mm/145–215mm", "material": "Woven Nylon", "price": "49 $", "description": null, "discontinued": true, "modelNumbers": {"38mm": "MNX52*", "42mm": "MNXM2"}, "additionalDetails": {}}, "australianPrice": null}
		]
		"""
	}

	#Preview("Prices, phone", traits: .fixedLayout(width: 393, height: 260)) {
		BandPricePreview().preferredColorScheme(.light)
	}

	#Preview("Prices, Mac, dark", traits: .fixedLayout(width: 900, height: 260)) {
		BandPricePreview().preferredColorScheme(.dark)
	}
#endif
