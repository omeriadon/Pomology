import Defaults
import SwiftUI

/// One subscription: what it is, what each plan costs, how the plans differ, what they share and where it all came from.
struct ServiceView: View {
	@Default(.region) private var region
	let service: Service

	var body: some View {
		let plans = service.plans(in: region)
		let split = ServiceFeatureSplit(service: service, plans: plans, region: region)
		let scroll = ScrollView {
			VStack(spacing: 30) {
				ServiceHeader(service: service)
				ServiceIntro(service: service, region: region)
				ServicePlans(plans: plans, region: region)
				if !split.different.isEmpty {
					ServiceComparison(groups: split.different, plans: plans, region: region)
				}
				if !split.same.isEmpty, let plan = plans.first {
					ServiceIncluded(
						title: plans.count == 1 ? String(localized: "What's Included") : String(localized: "Same in Every Plan"),
						groups: split.same,
						plan: plan,
						region: region
					)
				}
				ServiceNotes(notes: service.notes(in: region))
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

/// The service's rows, split into those that need a column for each plan and those with one answer for all of them.
private struct ServiceFeatureSplit {
	let different: [Service.Group]
	let same: [Service.Group]

	init(service: Service, plans: [Service.Plan], region: Region) {
		func groups(differing: Bool) -> [Service.Group] {
			service.groups.compactMap { group in
				let features = group.features.filter { feature in
					(Set(plans.map { feature.value(for: $0, in: region) }).count > 1) == differing
				}
				return features.isEmpty ? nil : Service.Group(id: group.id, title: group.title, symbol: group.symbol, features: features)
			}
		}
		different = groups(differing: true)
		same = groups(differing: false)
	}
}

/// Every plan and all its prices, in one list.
private struct ServicePlans: View {
	let plans: [Service.Plan]
	let region: Region

	var body: some View {
		ServiceSection(title: plans.count == 1 ? String(localized: "Price") : String(localized: "Plans")) {
			VStack(spacing: 0) {
				ForEach(plans) { plan in
					ServicePlanRow(plan: plan, region: region)
						.padding(14)
					if plan.id != plans.last?.id { Divider().padding(.leading, 14) }
				}
			}
			.background(Color.secondary.opacity(0.08), in: .rect(cornerRadius: 16, style: .continuous))
		}
	}
}

/// A plan's name with its prices at the other side, or under it by device when the price depends on the device.
private struct ServicePlanRow: View {
	/// The prices of one device, or of the whole plan when there's no label.
	private struct Tier: Identifiable {
		let label: String?
		var prices: [Service.Price]
		var id: String { label ?? "" }
	}

	let plan: Service.Plan
	let region: Region

	private var tiers: [Tier] {
		plan.prices(in: region).reduce(into: []) { tiers, price in
			if let index = tiers.firstIndex(where: { $0.label == price.label }) {
				tiers[index].prices.append(price)
			} else {
				tiers.append(Tier(label: price.label, prices: [price]))
			}
		}
	}

	var body: some View {
		let tiers = tiers
		let isByDevice = tiers.contains { $0.label != nil }
		let notes = plan.prices(in: region).compactMap(\.note)
		VStack(alignment: .leading, spacing: 10) {
			HStack(alignment: .firstTextBaseline, spacing: 16) {
				VStack(alignment: .leading, spacing: 2) {
					Text(plan.name).font(.headline)
					if let summary = plan.summary {
						Text(summary)
							.font(.subheadline)
							.foregroundStyle(.secondary)
					}
				}
				.frame(maxWidth: .infinity, alignment: .leading)
				if tiers.isEmpty {
					Text("Not sold in \(region.title)")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.trailing)
				} else if !isByDevice {
					prices(tiers.flatMap(\.prices))
				}
			}
			.accessibilityElement(children: .combine)
			if isByDevice {
				ForEach(tiers) { tier in
					HStack(alignment: .firstTextBaseline, spacing: 16) {
						Text(tier.label ?? plan.name)
							.font(.subheadline)
							.frame(maxWidth: .infinity, alignment: .leading)
						prices(tier.prices)
					}
					.accessibilityElement(children: .combine)
				}
			}
			ForEach(notes, id: \.self) { note in
				Text(note)
					.font(.caption)
					.foregroundStyle(.secondary)
			}
		}
	}

	private func prices(_ prices: [Service.Price]) -> some View {
		VStack(alignment: .trailing, spacing: 2) {
			ForEach(Array(prices.enumerated()), id: \.offset) { index, price in
				// The label already names the device, so "From" would be wrong beside it.
				Text(price.label == nil && price.amount(in: region) == nil ? unknownText(price) : price.text(in: region, isFrom: price.label == nil ? nil : false))
					.font(.subheadline.weight(index == 0 ? .semibold : .regular))
					.foregroundStyle(index == 0 ? .primary : .secondary)
			}
		}
		.multilineTextAlignment(.trailing)
		.fixedSize()
	}

	/// Says which price is unknown, as the ones beside it may not be.
	private func unknownText(_ price: Service.Price) -> String {
		price.period == .year ? String(localized: "Yearly price unknown") : price.text(in: region)
	}
}

/// What the plan includes, as a plain list. There's nothing to compare, so it has no ticks or columns.
private struct ServiceIncluded: View {
	let title: String
	let groups: [Service.Group]
	let plan: Service.Plan
	let region: Region

	var body: some View {
		let showsMarks = groups.flatMap(\.features).contains(where: \.hasMark)
		ServiceSection(title: title) {
			ForEach(groups) { group in
				VStack(alignment: .leading, spacing: 16) {
					if !group.repeatsItsRow {
						ServiceGroupTitle(group: group)
					}
					LazyVGrid(columns: [GridItem(.adaptive(minimum: 270), spacing: 20, alignment: .topLeading)], alignment: .leading, spacing: 16) {
						ForEach(group.features) { feature in
							ServiceIncludedRow(
								feature: feature,
								value: feature.value(for: plan, in: region),
								region: region,
								showsMark: showsMarks
							)
						}
					}
				}
				.padding(.top, 10)
			}
		}
	}
}

/// One thing in the subscription, with what it is written under it. Only what's missing or unknown says so.
private struct ServiceIncludedRow: View {
	@ScaledMetric(relativeTo: .body) private var markSize = 30
	let feature: Service.Feature
	let value: Service.Value
	let region: Region
	/// Whether any row has a picture, so the names line up.
	let showsMark: Bool

	private var isIncluded: Bool {
		switch value {
			case .included(false), .unknown: false
			default: true
		}
	}

	private var status: String? {
		switch value {
			case .included(true): nil
			case .included(false): String(localized: "Not included")
			case let .level(text): text
			case .unknown: String(localized: "Unknown")
		}
	}

	var body: some View {
		HStack(alignment: .top, spacing: 14) {
			if showsMark {
				ServiceMark(icon: feature.icon, symbol: feature.symbol, size: markSize)
					.foregroundStyle(isIncluded ? .primary : .tertiary)
			}
			VStack(alignment: .leading, spacing: 2) {
				Text(feature.label)
					.font(.body.weight(.medium))
					.foregroundStyle(isIncluded ? .primary : .secondary)
				if let status {
					Text(status).font(.subheadline)
				}
				ForEach([feature.detail, feature.note(in: region)].compactMap(\.self), id: \.self) { text in
					Text(text)
						.font(.subheadline)
						.foregroundStyle(.secondary)
				}
			}
			.frame(maxWidth: .infinity, alignment: .leading)
		}
		.accessibilityElement(children: .combine)
	}
}

private struct ServiceNotes: View {
	let notes: [String]

	var body: some View {
		if !notes.isEmpty {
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

#if DEBUG
	/// Shows the service from the catalogue this Mac or iPhone has already downloaded.
	private struct ServicePreview: View {
		@Environment(\.catalogue) private var catalogue
		let id: String

		var body: some View {
			NavigationStack {
				if let service = catalogue.services.first(where: { $0.id == id }) {
					ServiceView(service: service)
				} else {
					Text(verbatim: "Run the app and download the catalogue first")
				}
			}
			.fontDesign(.monospaced)
			.environment(Browser())
		}
	}

	#Preview("Compared, phone", traits: .fixedLayout(width: 393, height: 2600)) {
		ServicePreview(id: "service-apple-music").preferredColorScheme(.light)
	}

	#Preview("Most crowded, phone, dark", traits: .fixedLayout(width: 393, height: 3600)) {
		ServicePreview(id: "service-applecare").preferredColorScheme(.dark)
	}

	#Preview("One plan, Mac, dark", traits: .fixedLayout(width: 1100, height: 1500)) {
		ServicePreview(id: "service-apple-tv").preferredColorScheme(.dark)
	}

	#Preview("Compared, Mac", traits: .fixedLayout(width: 1100, height: 2200)) {
		ServicePreview(id: "service-icloud-plus").preferredColorScheme(.light)
	}
#endif
