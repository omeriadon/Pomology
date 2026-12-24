import SwiftUI

/// One band family's page: its heading, then a card for every colour.
struct BandFamilyView: View {
	let part: Part

	var body: some View {
		let bands = part.bands
		let cardBands = bands.compactMap { band in band.card.map { (band: band, card: $0) } }
		let store = bands.filter { $0.card == nil }
		VStack(alignment: .leading, spacing: 30) {
			BandFamilyHeader(part: part)
			if !cardBands.isEmpty {
				BandFamilyGrid(items: cardBands)
			}
			if !store.isEmpty {
				BandStoreSection(title: part.chart == nil ? "Colours" : "Also From Apple's Store", bands: store)
			}
		}
		.toolbar {
			ToolbarItem(placement: .primaryAction) {
				BandColumnsButton()
			}
		}
	}
}

private struct BandFamilyHeader: View {
	let part: Part

	var body: some View {
		VStack(alignment: .leading, spacing: 12) {
			HStack(spacing: 10) {
				MakerLogo(maker: part.bandMaker, height: 20)
				if let wordmark = part.chart?.wordmark {
					Text(wordmark).font(.subheadline.weight(.medium))
				}
			}
			Text(part.name)
				.font(.largeTitle.bold())
				.accessibilityAddTraits(.isHeader)
			if let section = part.chart?.section {
				Text(section)
					.font(.subheadline)
					.foregroundStyle(.secondary)
			}
			Text(part.chart?.description ?? part.summary)
				.lineSpacing(4)
				.textSelection(.enabled)
			ForEach(part.chart?.notes ?? [], id: \.self) { note in
				Text(note)
					.foregroundStyle(.secondary)
					.textSelection(.enabled)
			}
			if let sizes = part.bandSizes {
				Label(sizeText(sizes), systemImage: "applewatch")
					.font(.subheadline.monospaced())
					.foregroundStyle(.secondary)
			}
		}
	}
}

private struct BandFamilyGrid: View {
	let items: [(band: Band, card: ChartBand)]

	var body: some View {
		BandGridFade { columns in
			LazyVGrid(columns: columns, spacing: 16) {
				ForEach(items, id: \.band.id) { item in
					RouteLink(route: item.band.route) {
						BandCardView(band: item.card)
							.overlay(alignment: .topTrailing) {
								BandMarks(band: item.band)
							}
					}
					.contextMenu { BandActions(band: item.band) }
				}
			}
		}
	}
}

private struct BandStoreSection: View {
	let title: LocalizedStringKey
	let bands: [Band]

	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			Text(title)
				.font(.title2.bold())
				.accessibilityAddTraits(.isHeader)
			BandGridFade { columns in
				LazyVGrid(columns: columns, spacing: 16) {
					ForEach(bands) { band in
						RouteLink(route: band.route) {
							VStack(spacing: 6) {
								BandPhoto(asset: band.image, colour: band.colour)
									.aspectRatio(1, contentMode: .fit)
									.overlay(alignment: .topTrailing) {
										BandMarks(band: band)
									}
								Text(band.name)
									.font(.subheadline)
									.multilineTextAlignment(.center)
							}
							.contentShape(.rect)
							.accessibilityElement(children: .combine)
						}
						.contextMenu { BandActions(band: band) }
					}
				}
			}
		}
	}
}

/// One colour on a family's page. Same look as the family cards on the bands list.
private struct BandCardView: View {
	let band: ChartBand

	var body: some View {
		let badges = BandBadge.badges(for: band)
		VStack(spacing: 8) {
			Color.clear
				.aspectRatio(1, contentMode: .fit)
				.overlay {
					BandPhoto(asset: band.image)
				}
				.overlay(alignment: .bottomTrailing) {
					// Badges sit on the photo's bottom-right corner and grow leftwards.
					if !badges.isEmpty {
						HStack(spacing: 4) {
							ForEach(badges) { badge in
								badge.icon(side: badge.isStriped ? 26 : 16)
									.font(.caption)
									.foregroundStyle(badge.style)
									.padding(badge.isStriped ? 0 : 5)
									.background {
										Capsule().fill(.background)
									}
									.accessibilityLabel(badge.label)
							}
						}
						.padding(6)
					}
				}
			VStack(spacing: 4) {
				Text(band.name)
					.font(.subheadline.weight(.medium))
				if let subtitle = band.subtitle {
					Text(subtitle)
						.font(.caption)
						.foregroundStyle(.secondary)
				}
				if let release = band.release {
					Text(release)
						.font(.caption)
						.foregroundStyle(.secondary)
				}
				if let sizes = band.caseSizes {
					Text(figuresMonospaced(sizeText(sizes), font: .caption2))
						.foregroundStyle(.secondary)
				}
			}
			.padding(.horizontal, 8)
			Spacer(minLength: 0)
		}
		.multilineTextAlignment(.center)
		.padding(.bottom, 4)
		.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
		.contentShape(.rect)
		.bandCardChrome()
		.accessibilityElement(children: .combine)
	}
}
