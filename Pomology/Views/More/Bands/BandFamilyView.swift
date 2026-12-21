import SwiftUI

/// One band family's page: its heading, then a card for every colour.
struct BandFamilyView: View {
	@Environment(Browser.self) private var browser
	@Environment(\.screenScope) private var scope
	let part: Part
	let chart: BandChart
	@State private var selected: Band?

	var body: some View {
		let bands = part.bands
		let cardBands = bands.compactMap { band in band.card.map { (band: band, card: $0) } }
		let store = bands.filter { $0.card == nil }
		VStack(alignment: .leading, spacing: 30) {
			BandFamilyHeader(name: part.name, chart: chart)
			BandFamilyGrid(items: cardBands) { selected = $0 }
			if !store.isEmpty {
				BandStoreSection(bands: store) { selected = $0 }
			}
		}
		.toolbar {
			ToolbarItem(placement: .primaryAction) {
				BandColumnsButton()
			}
		}
		.sheet(item: $selected) { band in
			BandDetail(band: band)
				.hidesTabBar()
		}
		.onAppear {
			if let sheet = browser.openSheet, sheet.page == "\(scope)/part.\(part.id)" {
				selected = part.bands.first { $0.colour.id == sheet.item }
			}
		}
		.onChange(of: selected?.colour.id) { _, newValue in
			browser.setSheet(newValue, on: "\(scope)/part.\(part.id)")
		}
	}
}

private struct BandFamilyHeader: View {
	let name: String
	let chart: BandChart

	var body: some View {
		VStack(alignment: .leading, spacing: 12) {
			HStack(spacing: 10) {
				MakerLogo(maker: chart.maker, height: 20)
				if let wordmark = chart.wordmark {
					Text(wordmark).font(.subheadline.weight(.medium))
				}
			}
			Text(name)
				.font(.largeTitle.bold())
				.accessibilityAddTraits(.isHeader)
			if let section = chart.section {
				Text(section)
					.font(.subheadline)
					.foregroundStyle(.secondary)
			}
			Text(chart.description)
				.fontDesign(.serif)
				.lineSpacing(4)
				.textSelection(.enabled)
			ForEach(chart.notes, id: \.self) { note in
				Text(note)
					.fontDesign(.serif)
					.foregroundStyle(.secondary)
					.textSelection(.enabled)
			}
			if let sizes = chart.caseSizes {
				Label(sizeText(sizes), systemImage: "applewatch")
					.font(.subheadline.monospaced())
					.foregroundStyle(.secondary)
			}
		}
	}
}

private struct BandFamilyGrid: View {
	let items: [(band: Band, card: ChartBand)]
	let onSelect: (Band) -> Void

	var body: some View {
		BandGridFade { columns in
			LazyVGrid(columns: columns, spacing: 16) {
				ForEach(items, id: \.band.id) { item in
					Button {
						onSelect(item.band)
					} label: {
						BandCardView(band: item.card)
							.overlay(alignment: .topTrailing) {
								BandMarks(band: item.band)
							}
					}
					.buttonStyle(.plain)
					.contextMenu { BandActions(band: item.band) }
				}
			}
		}
	}
}

private struct BandStoreSection: View {
	let bands: [Band]
	let onSelect: (Band) -> Void

	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			Text("Also From Apple's Store")
				.font(.title2.bold())
				.accessibilityAddTraits(.isHeader)
			BandGridFade { columns in
				LazyVGrid(columns: columns, spacing: 16) {
					ForEach(bands) { band in
						Button {
							onSelect(band)
						} label: {
							VStack(spacing: 6) {
								BandPhoto(asset: band.image)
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
						.buttonStyle(.plain)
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
								badge.icon
									.font(.caption)
									.foregroundStyle(badge.style)
									.frame(minWidth: badge.isStriped ? 26 : 16, minHeight: badge.isStriped ? 26 : 16)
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
		.fontDesign(.default)
		.multilineTextAlignment(.center)
		.padding(.bottom, 4)
		.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
		.contentShape(.rect)
		.bandCardChrome()
		.accessibilityElement(children: .combine)
	}
}
