import Defaults
import SwiftUI

/// Every plan side by side, laid out like Compare. When the plans don't fit, the table scrolls sideways
/// while each row's name stays put, and the plan names stay at the top of the window.
struct ServiceComparison: View {
	@Default(.serviceDifferencesOnly) private var differencesOnly
	/// The narrowest a column can be and still be read.
	@ScaledMetric private var minimumColumn = 104
	@ScaledMetric(relativeTo: .caption) private var markSize = 18
	@State private var width: CGFloat = 0
	@State private var tableHeight: CGFloat = 0
	@State private var headerHeight: CGFloat = 0
	let service: Service
	let plans: [Service.Plan]
	let region: Region

	/// Space outside the table, inside its edges and between columns, the same as Compare.
	private static let outer: CGFloat = 16
	private static let inner: CGFloat = 12
	private static let spacing: CGFloat = 12

	var body: some View {
		let count = CGFloat(plans.count)
		let room = max(0, width - 2 * (Self.outer + Self.inner))
		let column = max(min(minimumColumn, room), (room - Self.spacing * (count - 1)) / count)
		let tableWidth = column * count + Self.spacing * (count - 1) + 2 * Self.inner
		VStack(spacing: 14) {
			Toggle("Differences Only", isOn: $differencesOnly)
				.toggleStyle(.button)
			ScrollView(.horizontal) {
				table(column: column, labelWidth: room)
					.frame(width: tableWidth)
					.padding(.horizontal, Self.outer)
					.frame(minWidth: width)
			}
			.scrollBounceBehavior(.basedOnSize, axes: .horizontal)
		}
		.frame(maxWidth: 980)
		.frame(maxWidth: .infinity)
		.onGeometryChange(for: CGFloat.self) { min($0.size.width, 980) } action: { width = $0 }
	}

	private func table(column: CGFloat, labelWidth: CGFloat) -> some View {
		let showsMarks = service.groups.flatMap(\.features).contains(where: \.hasMark)
		let groups = service.groups.compactMap { group -> (group: Service.Group, features: [Service.Feature])? in
			let features = group.features.filter { !differencesOnly || differs($0) }
			return features.isEmpty ? nil : (group, features)
		}
		let limit = max(0, tableHeight - headerHeight)
		return VStack(alignment: .leading, spacing: 26) {
			header(column: column)
				.onGeometryChange(for: CGFloat.self, of: \.size.height) { headerHeight = $0 }
				// Holds it at the top while the rows go by under it.
				.visualEffect { content, proxy in
					content.offset(y: min(limit, max(0, -proxy.frame(in: .scrollView(axis: .vertical)).minY)))
				}
				.zIndex(1)
			if groups.isEmpty {
				Text("These plans don't differ here.")
					.foregroundStyle(.secondary)
					.modifier(StaysInView(width: labelWidth, rest: Self.outer + Self.inner))
			}
			ForEach(groups, id: \.group.id) { entry in
				VStack(alignment: .leading, spacing: 10) {
					ServiceGroupTitle(group: entry.group)
						.modifier(StaysInView(width: labelWidth, rest: Self.outer + Self.inner))
					ForEach(entry.features) { feature in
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
						if feature.id != entry.features.last?.id { Divider() }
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
				VStack(alignment: .leading, spacing: 4) {
					Text(plan.name).font(.headline)
					Text(plan.priceText(in: region))
						.font(.caption)
						.foregroundStyle(.secondary)
				}
				.frame(width: column, alignment: .leading)
				.accessibilityElement(children: .combine)
				.accessibilityAddTraits(.isHeader)
			}
		}
		.padding(Self.inner)
		.glassEffect(in: .rect(cornerRadius: 18))
		.padding(.top, 8)
	}

	/// Unknown isn't a difference.
	private func differs(_ feature: Service.Feature) -> Bool {
		Set(plans.map { feature.value(for: $0, in: region) }.filter { $0 != .unknown }).count > 1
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
