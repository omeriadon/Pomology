import SwiftUI

/// The rows that differ between plans, side by side, laid out like Compare. When the plans don't fit, the table scrolls sideways
/// while each row's name stays put, and the plan names stay at the top of the window.
struct ServiceComparison: View {
	/// The narrowest a column can be and still be read.
	@ScaledMetric private var minimumColumn = 104
	@ScaledMetric(relativeTo: .caption) private var markSize = 18
	@State private var width: CGFloat = 0
	@State private var tableHeight: CGFloat = 0
	@State private var headerHeight: CGFloat = 0
	let groups: [Service.Group]
	let plans: [Service.Plan]
	let region: Region

	/// Space outside the table, inside its edges and between columns. The first two add up to the margin of the page's other sections.
	private static let outer: CGFloat = 8
	private static let inner: CGFloat = 12
	private static let spacing: CGFloat = 12

	var body: some View {
		let count = CGFloat(plans.count)
		let room = max(0, width - 2 * (Self.outer + Self.inner))
		let column = max(min(minimumColumn, room), (room - Self.spacing * (count - 1)) / count)
		let tableWidth = column * count + Self.spacing * (count - 1) + 2 * Self.inner
		// As wide as the page's other sections, or wider when there are too many plans for that.
		let widest: CGFloat = plans.count > 4 ? 980 : 720
		VStack(alignment: .leading, spacing: 10) {
			Text("What's Different")
				.font(.title2.bold())
				.accessibilityAddTraits(.isHeader)
				.padding(.horizontal, Self.outer + Self.inner)
			ScrollView(.horizontal) {
				table(column: column, labelWidth: room)
					.frame(width: tableWidth)
					.padding(.horizontal, Self.outer)
					.frame(minWidth: width)
			}
			.scrollBounceBehavior(.basedOnSize, axes: .horizontal)
		}
		.frame(maxWidth: widest)
		.frame(maxWidth: .infinity)
		.onGeometryChange(for: CGFloat.self) { min($0.size.width, widest) } action: { width = $0 }
	}

	private func table(column: CGFloat, labelWidth: CGFloat) -> some View {
		let showsMarks = groups.flatMap(\.features).contains(where: \.hasMark)
		let limit = max(0, tableHeight - headerHeight)
		return VStack(alignment: .leading, spacing: 26) {
			header(column: column)
				.onGeometryChange(for: CGFloat.self, of: \.size.height) { headerHeight = $0 }
				// Holds it at the top while the rows go by under it.
				.visualEffect { content, proxy in
					content.offset(y: min(limit, max(0, -proxy.frame(in: .scrollView(axis: .vertical)).minY)))
				}
				.zIndex(1)
			ForEach(groups) { group in
				VStack(alignment: .leading, spacing: 10) {
					if !group.repeatsItsRow {
						ServiceGroupTitle(group: group)
							.modifier(StaysInView(width: labelWidth, rest: Self.outer + Self.inner))
					}
					ForEach(group.features) { feature in
						VStack(alignment: .leading, spacing: 4) {
							ServiceFeatureLabel(feature: feature, region: region, markSize: showsMarks ? markSize : nil)
								.modifier(StaysInView(width: labelWidth, rest: Self.outer + Self.inner))
							HStack(alignment: .top, spacing: Self.spacing) {
								ForEach(plans) { plan in
									ServiceValueView(value: feature.value(for: plan, in: region), accessibilityPrefix: "\(plan.name), \(feature.label)")
										.frame(width: column, alignment: .leading)
								}
							}
						}
						.padding(.vertical, 2)
						if feature.id != group.features.last?.id { Divider() }
					}
				}
				.padding(.horizontal, Self.inner)
			}
		}
		.onGeometryChange(for: CGFloat.self, of: \.size.height) { tableHeight = $0 }
	}

	private func header(column: CGFloat) -> some View {
		HStack(alignment: .top, spacing: Self.spacing) {
			ForEach(plans) { plan in
				Text(plan.name)
					.font(.subheadline.bold())
					.frame(width: column, alignment: .leading)
					.accessibilityAddTraits(.isHeader)
			}
		}
		.padding(Self.inner)
		.glassEffect(in: .rect(cornerRadius: 18))
		.padding(.top, 8)
	}
}

/// Keeps a row's name on screen while the table scrolls sideways.
private struct StaysInView: ViewModifier {
	let width: CGFloat
	/// Where it sits before any scrolling.
	let rest: CGFloat

	func body(content: Content) -> some View {
		let rest = rest
		content
			.frame(width: width, alignment: .leading)
			.visualEffect { content, proxy in
				content.offset(x: max(0, rest - proxy.frame(in: .scrollView(axis: .horizontal)).minX))
			}
	}
}

extension Service.Group {
	/// Whether its only row has the same name, which makes the title pointless.
	var repeatsItsRow: Bool { features.count == 1 && features[0].label == title }
}

struct ServiceGroupTitle: View {
	let group: Service.Group

	var body: some View {
		Group {
			if let symbol = group.symbol {
				Label {
					Text(group.title)
				} icon: {
					Image(anySymbol: symbol)
				}
			} else {
				Text(group.title)
			}
		}
		.font(.title3.bold())
		.accessibilityAddTraits(.isHeader)
	}
}

/// A row's name. Tapping one with more to say shows it.
struct ServiceFeatureLabel: View {
	@State private var showsDetail = false
	let feature: Service.Feature
	let region: Region
	/// Nil when no row in the table has a picture.
	let markSize: CGFloat?

	var body: some View {
		let text = [feature.detail, feature.note(in: region)].compactMap(\.self)
		if text.isEmpty {
			label(hasMore: false)
		} else {
			Button {
				showsDetail = true
			} label: {
				label(hasMore: true)
					.contentShape(.rect)
			}
			.buttonStyle(.plain)
			.accessibilityHint("Shows more about it")
			.popover(isPresented: $showsDetail) {
				VStack(alignment: .leading, spacing: 8) {
					Text(feature.label).font(.headline)
					ForEach(text, id: \.self) { Text($0).font(.subheadline) }
				}
				.fixedSize(horizontal: false, vertical: true)
				.frame(idealWidth: 280, maxWidth: 320, alignment: .leading)
				.padding()
				.presentationCompactAdaptation(.popover)
			}
		}
	}

	private func label(hasMore: Bool) -> some View {
		HStack(spacing: 6) {
			if let markSize {
				ServiceMark(icon: feature.icon, symbol: feature.symbol, size: markSize)
			}
			Text(feature.label)
				.multilineTextAlignment(.leading)
			if hasMore {
				Image(systemName: "info.circle")
					.imageScale(.small)
					.accessibilityHidden(true)
			}
		}
		.font(.caption)
		.foregroundStyle(.secondary)
	}
}

/// One plan's answer for one row. The shapes differ, so it never relies on colour.
struct ServiceValueView: View {
	let value: Service.Value
	/// The plan and the row, for VoiceOver.
	let accessibilityPrefix: String

	var body: some View {
		Group {
			switch value {
				case .included(true):
					Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
				case .included(false):
					Image(systemName: "xmark").foregroundStyle(.tertiary)
				case let .level(text):
					Text(text)
						// Wraps rather than being cut off when the row is measured short.
						.fixedSize(horizontal: false, vertical: true)
				case .unknown:
					Text("Unknown").foregroundStyle(.tertiary)
			}
		}
		.accessibilityElement(children: .ignore)
		.accessibilityLabel("\(accessibilityPrefix): \(spoken)")
	}

	private var spoken: String {
		switch value {
			case .included(true): String(localized: "included")
			case .included(false): String(localized: "not included")
			case let .level(text): text
			case .unknown: String(localized: "unknown")
		}
	}
}
