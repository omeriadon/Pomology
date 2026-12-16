import SwiftUI

struct BandDetail: View {
	@Environment(\.dismiss) private var dismiss
	let band: ChartBand
	let part: Part

	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(spacing: 18) {
					BandPhoto(asset: band.image)
						.aspectRatio(1, contentMode: .fit)
						.frame(maxWidth: 288)
					if let gallery = band.page?.gallery, !gallery.isEmpty {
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
									.accessibilityLabel(band.page?.galleryAlt.indices.contains(index) == true ? band.page?.galleryAlt[index] ?? "Band gallery image" : "Band gallery image")
								}
							}
						}
					}
					VStack(spacing: 4) {
						Text(band.name)
							.font(.title.bold())
							.accessibilityAddTraits(.isHeader)
						if let subtitle = band.subtitle {
							Text(subtitle).foregroundStyle(.secondary)
						}
					}
					.multilineTextAlignment(.center)

					VStack(spacing: 0) {
						row("Family", part.name)
						row("Released", band.release)
						row("Model Numbers", band.models?.joined(separator: "\n"))
						row("Case Sizes", band.caseSizes.map(sizeText))
						if let page = band.page {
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

					VStack(alignment: .leading, spacing: 10) {
						ForEach(BandBadge.badges(for: band)) { badge in
							Label {
								Text(badge.label)
							} icon: {
								badge.icon
									.foregroundStyle(badge.style)
									.frame(minWidth: 18, minHeight: 18)
							}
						}
					}
					.frame(maxWidth: .infinity, alignment: .leading)
				}
				.frame(maxWidth: 480)
				.padding(20)
				.frame(maxWidth: .infinity)
			}
			.scrollIndicators(.visible)
			.toolbarTitleView(band.name)
			.toolbar {
				ToolbarItem(placement: .primaryAction) {
					ColourOwnButton(part: part, colour: part.colour(of: band))
				}
				ToolbarItem(placement: .confirmationAction) {
					Button("Done") { dismiss() }
				}
			}
		}
		.frame(minWidth: 320, minHeight: 480)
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
