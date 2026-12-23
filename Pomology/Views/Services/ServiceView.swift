import Defaults
import SwiftUI

/// One subscription: what it is, its plans, what each includes and where the prices came from.
struct ServiceView: View {
	@Default(.region) private var region
	let service: Service

	var body: some View {
		let plans = service.plans(in: region)
		let scroll = ScrollView {
			VStack(spacing: 30) {
				ServiceHeader(service: service)
				ServiceIntro(service: service, region: region)
				if plans.count == 1, let plan = plans.first {
					ServiceIncluded(service: service, plan: plan, region: region)
				} else {
					ServiceComparison(service: service, plans: plans, region: region)
				}
				ServicePrices(plans: plans, region: region)
				ServiceNotes(service: service)
				ServiceSources(service: service)
			}
			.padding(.bottom, 24)
		}
		Group {
			if service.hasMark {
				scroll.detailHeaderScroll(isWhite: false)
			} else {
				scroll
					.scrollEdgeEffectStyle(.soft, for: .all)
					.toolbarTitleDisplayMode(.inline)
			}
		}
		.returnsToTop(for: service.id)
		.shareCardToolbar(.service(service.id), title: service.name, artwork: ShareCardArtwork(asset: service.icon)) {
			ServiceShareCard(service: service, region: region)
		}
	}
}

private struct ServiceHeader: View {
	let service: Service

	var body: some View {
		if service.hasMark {
			DetailHeader(isWhite: false, title: service.name) {
				ServiceMark(icon: service.icon, symbol: service.symbol, size: 200, quality: .large)
			} subtitle: {
				tagline
			}
		} else {
			VStack(spacing: 6) {
				Text(service.name)
					.font(.largeTitle.bold())
					.multilineTextAlignment(.center)
					.accessibilityAddTraits(.isHeader)
				tagline.font(.subheadline)
			}
			.padding([.horizontal, .top], 20)
		}
	}

	private var tagline: some View {
		Text(service.tagline)
			.foregroundStyle(.secondary)
			.multilineTextAlignment(.center)
	}
}

/// A titled block in the page's reading width.
private struct ServiceSection<Content: View>: View {
	var title: String?
	@ViewBuilder let content: Content

	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			if let title {
				Text(title)
					.font(.title2.bold())
					.accessibilityAddTraits(.isHeader)
			}
			content
		}
		.frame(maxWidth: 680, alignment: .leading)
		.padding(.horizontal, 20)
		.frame(maxWidth: .infinity)
	}
}

private struct ServiceIntro: View {
	let service: Service
	let region: Region

	var body: some View {
		ServiceSection {
			if !service.isSold(in: region) {
				Label("Not sold in \(region.title)", systemImage: "exclamationmark.circle")
					.font(.headline)
			}
			Text(service.summary)
				.lineSpacing(4)
				.textSelection(.enabled)
			if let trial = service.trial {
				fact("Free Trial", trial)
			}
			if let launched = service.launched {
				fact("Launched", CatalogueDates.title(launched))
			}
		}
	}

	private func fact(_ title: LocalizedStringKey, _ value: String) -> some View {
		VStack(alignment: .leading, spacing: 2) {
			Text(title).font(.caption).foregroundStyle(.secondary)
			Text(value)
		}
		.accessibilityElement(children: .combine)
	}
}

/// What a subscription with one plan includes.
private struct ServiceIncluded: View {
	@ScaledMetric(relativeTo: .caption) private var markSize = 18
	let service: Service
	let plan: Service.Plan
	let region: Region

	var body: some View {
		let showsMarks = service.groups.flatMap(\.features).contains(where: \.hasMark)
		ServiceSection {
			Text(plan.priceText(in: region))
				.font(.title3.bold())
			ForEach(service.groups) { group in
				VStack(alignment: .leading, spacing: 10) {
					ServiceGroupTitle(group: group)
					ForEach(group.features) { feature in
						HStack(spacing: 12) {
							ServiceFeatureLabel(feature: feature, region: region, markSize: showsMarks ? markSize : nil)
								.frame(maxWidth: .infinity, alignment: .leading)
							ServiceValueView(value: feature.value(for: plan, in: region), accessibilityPrefix: "\(plan.name), \(feature.label)")
						}
						if feature.id != group.features.last?.id { Divider() }
					}
				}
				.padding(.top, 12)
			}
		}
	}
}

/// Every price of the plans that have more to say than the one above.
private struct ServicePrices: View {
	let plans: [Service.Plan]
	let region: Region

	var body: some View {
		let detailed = plans.filter { plan in
			let prices = plan.prices(in: region)
			return plan.summary != nil || prices.count > 1 || prices.contains { $0.note != nil || $0.label != nil }
		}
		if !detailed.isEmpty {
			ServiceSection(title: String(localized: "Prices")) {
				ForEach(detailed) { plan in
					VStack(alignment: .leading, spacing: 6) {
						Text(plan.name).font(.headline)
						if let summary = plan.summary {
							Text(summary)
								.font(.subheadline)
								.foregroundStyle(.secondary)
						}
						ForEach(Array(plan.prices(in: region).enumerated()), id: \.offset) { _, price in
							VStack(alignment: .leading, spacing: 2) {
								if let label = price.label {
									Text(label).font(.caption).foregroundStyle(.secondary)
								}
								Text(price.text(in: region))
								if let note = price.note {
									Text(note).font(.caption).foregroundStyle(.secondary)
								}
							}
							.accessibilityElement(children: .combine)
						}
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					if plan.id != detailed.last?.id { Divider() }
				}
			}
		}
	}
}

private struct ServiceNotes: View {
	let service: Service

	var body: some View {
		if let notes = service.notes, !notes.isEmpty {
			ServiceSection(title: String(localized: "Good to Know")) {
				ForEach(notes, id: \.self) { note in
					Text(note).textSelection(.enabled)
				}
			}
		}
	}
}

private struct ServiceSources: View {
	let service: Service

	var body: some View {
		ServiceSection(title: String(localized: "Sources")) {
			VStack(spacing: 0) {
				let sources = service.sources.sorted { $0.key < $1.key }
				ForEach(sources, id: \.key) { entry in
					Link(destination: entry.value.url) {
						HStack {
							Label(entry.value.title, systemImage: "safari")
								.font(.subheadline.weight(.medium))
								.multilineTextAlignment(.leading)
							Spacer()
							Image(systemName: "arrow.up.right")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.secondary)
								.accessibilityHidden(true)
						}
						.padding(14)
						.contentShape(.rect)
					}
					if entry.key != sources.last?.key { Divider() }
				}
			}
			.background(Color.secondary.opacity(0.08), in: .rect(cornerRadius: 16, style: .continuous))
			Text("Prices checked \(CatalogueDates.title(service.pricesChecked))")
				.font(.footnote)
				.foregroundStyle(.secondary)
		}
	}
}
