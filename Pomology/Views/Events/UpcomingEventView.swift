import SwiftUI

/// The page for a predicted event. It's marked as a guess throughout, and only gives the month, quarter, half or year.
struct UpcomingEventView: View {
	let event: UpcomingEvent

	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 30) {
				UpcomingEventHeader(event: event)

				if let summary = event.summary {
					EventSection {
						Text(summary)
							.font(.title3)
							.fontDesign(.serif)
							.lineSpacing(4)
					}
				}

				if let products = event.products, !products.isEmpty {
					EventSection(title: "Expected Products", detail: "\(products.count)") {
						VStack(spacing: 14) {
							ForEach(products, id: \.self) { product in
								UpcomingProductCard(product: product)
							}
						}
					}
				}

				if let highlights = event.highlights, !highlights.isEmpty {
					EventSection(title: "Expected Highlights") {
						VStack(alignment: .leading, spacing: 18) {
							ForEach(highlights, id: \.self) { highlight in
								EventHighlight(symbol: highlight.symbol ?? "sparkles", title: highlight.title, detail: highlight.description)
							}
						}
					}
				}
			}
			.padding(.bottom, 20)
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
		.toolbarTitleDisplayMode(.inline)
		.returnsToTop(for: event.id)
		.shareLinkToolbar(.event(event.id), title: event.title)
	}
}

private struct UpcomingEventHeader: View {
	let event: UpcomingEvent

	var body: some View {
		let expected = event.expected
		let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
		EventSection {
			VStack(spacing: 14) {
				EventKicker(format: event.format, isPredicted: true)
				if let expected {
					Text(expected.title)
						.font(.system(.largeTitle, design: .serif, weight: .light))
						.foregroundStyle(.secondary)
				}
				Text(event.title)
					.font(.largeTitle.bold())
					.fontDesign(.serif)
					.accessibilityAddTraits(.isHeader)
				Label("Apple hasn't announced this.", systemImage: "questionmark.circle")
					.font(.footnote)
					.foregroundStyle(.secondary)
			}
			.multilineTextAlignment(.center)
			.padding(28)
			.frame(maxWidth: .infinity)
			.background {
				shape.fill(LinearGradient(colors: [.appAccent.opacity(0.16), .appAccent.opacity(0.03)], startPoint: .top, endPoint: .bottom))
			}
			.overlay {
				shape.strokeBorder(Color.appAccent.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [8, 6]))
			}
			.accessibilityElement(children: .combine)
			.padding(.top, 12)
		}
	}
}

private struct UpcomingProductCard: View {
	@Environment(\.catalogue) private var catalogue
	let product: UpcomingEvent.Product

	var body: some View {
		let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
		let category = DeviceCategory(rawValue: product.category)
		VStack(alignment: .leading, spacing: 10) {
			Label {
				Text(product.name).font(.headline)
			} icon: {
				Image(systemName: category?.symbol ?? "questionmark").foregroundStyle(.tint)
			}
			if let note = product.note {
				Text(note)
					.font(.subheadline)
					.foregroundStyle(.secondary)
			}
			if let device = product.replaces.flatMap(catalogue.device) {
				Divider()
				Text("Would replace")
					.font(.caption)
					.foregroundStyle(.secondary)
				RouteLink(route: .device(device.id)) {
					CatalogueRow(title: device.name, showsChevron: true) { _ in
						DeviceArt(device: device)
					}
				}
			}
		}
		.padding(16)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(.thinMaterial, in: shape)
		.overlay {
			shape.strokeBorder(.tertiary, style: StrokeStyle(lineWidth: 1, dash: [6, 5]))
		}
	}
}

#Preview("Sample prediction") {
	NavigationStack {
		UpcomingEventView(event: UpcomingEvent.samples[1])
	}
	.environment(Browser())
}
