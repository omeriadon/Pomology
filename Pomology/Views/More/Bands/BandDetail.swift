import SwiftUI

/// One band's page.
struct BandDetail: View {
	let band: Band

	var body: some View {
		ScrollView {
			VStack(spacing: 18) {
				BandPhoto(asset: band.image, colour: band.colour)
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
				row("Price", page.price)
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
