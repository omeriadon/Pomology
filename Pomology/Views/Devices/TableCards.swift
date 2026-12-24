import Defaults
import SwiftUI

/// Opens a small card of settings from what they change. On iPhone and iPad it lifts out with Portal. The Mac shows a popover.
struct TableCardButton<Tag: View, Card: View>: View {
	/// How much the tag swells in flight.
	var pop: CGFloat = 0.5
	@ViewBuilder let tag: Tag
	@ViewBuilder let card: Card
	#if !canImport(UIKit)
		@State private var isShowing = false
	#endif

	var body: some View {
		#if canImport(UIKit)
			LiftCard(pop: pop) { tag } card: { card }
		#else
			Button { isShowing = true } label: { tag }
				.buttonStyle(.plain)
				.popover(isPresented: $isShowing, arrowEdge: .bottom) { card }
		#endif
	}
}

/// A table column's title, and which way it's sorted.
struct TableColumnTitle: View {
	@ScaledMetric private var textSize = 11
	let title: String
	/// `nil` when the table is sorted by something else.
	let order: SortOrder?

	var body: some View {
		HStack(spacing: 3) {
			Text(title).lineLimit(2).multilineTextAlignment(.leading)
			if let order {
				Image(systemName: order == .forward ? "chevron.up" : "chevron.down")
					.imageScale(.small)
					.accessibilityLabel(order == .forward ? "Ascending" : "Descending")
			}
		}
		.font(.system(size: textSize, weight: .semibold))
		.foregroundStyle(order == nil ? .secondary : .primary)
	}
}

/// One column's sorting and colours.
struct TableColumnCard: View {
	@Default(.units) private var units
	@Default(.tableUncoloured) private var uncoloured
	@Default(.tableHighlights) private var highlights
	/// Handed over, as the card is shown outside the table.
	let browser: Browser
	let catalogue: Catalogue
	let category: DeviceCategory
	let property: Property
	let shading: TableShading
	let titleSize: CGSize

	private var rowID: String { Catalogue.columnRowID(for: property) }
	private var key: String { TableShading.key(for: property, in: category) }
	private var isColoured: Bool { highlights && !uncoloured.contains(key) }
	private var order: SortOrder? {
		browser.sortOrder.first.flatMap { $0.rowID == rowID ? $0.order : nil }
	}

	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			TableColumnTitle(title: property.label, order: order)
				.frame(width: titleSize.width, height: titleSize.height, alignment: .leading)
				.liftSlot(true)
				.accessibilityAddTraits(.isHeader)
			Picker("Sort", selection: Binding { order } set: { order in
				if let order { browser.sortOrder = [SpecComparator(rowID: rowID, order: order)] }
			}) {
				Text("Ascending").tag(SortOrder?.some(.forward))
				Text("Descending").tag(SortOrder?.some(.reverse))
			}
			.pickerStyle(.segmented)
			.buttonSizing(.flexible)
			// Nothing to colour when every device has the same value.
			if !shading.bands.isEmpty {
				HStack {
					Text("Colours").accessibilityHidden(true)
					Spacer(minLength: 8)
					Toggle("Colours", isOn: colours)
						.toggleStyle(.switch)
						.toggleAccent()
				}
				.font(.subheadline)
				legend
			}
		}
		.labelsHidden()
		.padding(14)
		.frame(width: 250)
		.animation(.smooth(duration: 0.25), value: isColoured)
		.haptic(.selection, trigger: isColoured)
	}

	private var colours: Binding<Bool> {
		Binding { isColoured } set: { isOn in
			if isOn {
				uncoloured.remove(key)
				highlights = true
			} else {
				uncoloured.insert(key)
			}
		}
	}

	/// What each colour covers. Dims instead of going away, because the card can't change size while it's open.
	private var legend: some View {
		let formatter = SpecFormatter(units: units, catalogue: catalogue)
		let rows = (shading.bands.count + 1) / 2
		return HStack(alignment: .top, spacing: 10) {
			ForEach(0 ..< 2, id: \.self) { column in
				VStack(alignment: .leading, spacing: 5) {
					ForEach(0 ..< rows, id: \.self) { line in
						let index = column * rows + line
						HStack(spacing: 6) {
							if index < shading.bands.count {
								let band = shading.bands[index]
								let low = formatter.compact(band.low)
								let high = formatter.compact(band.high)
								RoundedRectangle(cornerRadius: 4, style: .continuous)
									.fill(band.colour.colour)
									.frame(width: 14, height: 14)
								Text(verbatim: low == high ? low : "\(low) – \(high)")
									.font(.caption2.monospaced())
									.lineLimit(1)
									.minimumScaleFactor(0.6)
							}
						}
						.frame(maxWidth: .infinity, minHeight: 16, maxHeight: 16, alignment: .leading)
					}
				}
			}
		}
		.opacity(isColoured ? 1 : 0.3)
	}
}

/// Every spec the table can show for one kind of device, to turn on and off. The table changes straight away.
struct TableColumnsCard: View {
	@Default(.tableColumns) private var tableColumns
	@Default(.tableHighlights) private var highlights
	/// Handed over, as the card is shown outside the table.
	let catalogue: Catalogue
	let category: DeviceCategory

	var body: some View {
		VStack(spacing: 0) {
			HStack {
				Text("Columns").font(.headline)
				Spacer()
				Button("Reset") { tableColumns[category.rawValue] = nil }
					.buttonStyle(.plain)
					.foregroundStyle(tableColumns[category.rawValue] == nil ? .tertiary : .primary)
					.disabled(tableColumns[category.rawValue] == nil)
			}
			.padding(.bottom, 8)
			HStack {
				Text("Highlight Values").accessibilityHidden(true)
				Spacer(minLength: 8)
				Toggle("Highlight Values", isOn: $highlights)
					.labelsHidden()
					.toggleStyle(.switch)
					.toggleAccent()
			}
			.padding(.bottom, 8)
			Divider()
			ScrollView {
				TableColumnChoices(catalogue: catalogue, category: category)
					.padding(.bottom, 10)
			}
			.scrollEdgeEffectStyle(.soft, for: .all)
			.frame(height: 380)
		}
		.font(.subheadline)
		.padding([.horizontal, .top], 14)
		.frame(width: 270)
		.haptic(.selection, trigger: highlights)
	}
}

private struct TableColumnChoices: View {
	@Default(.tableColumns) private var tableColumns
	let catalogue: Catalogue
	let category: DeviceCategory

	var body: some View {
		let options = catalogue.tableOptions(for: category)
		let devices = catalogue.devices.filter { $0.category == category.rawValue }
		let shown = Set(tableColumns[category.rawValue] ?? options.filter { $0.level == .simple }.map(\.key))
		LazyVStack(alignment: .leading, spacing: 0) {
			ForEach(catalogue.sections) { section in
				let properties = options.filter { $0.section == section.id }
				if !properties.isEmpty {
					let keys = properties.map(\.key)
					let showsAll = shown.isSuperset(of: keys)
					let title = section.title(for: devices)
					HStack {
						Label(title, systemImage: section.symbol)
							.accessibilityAddTraits(.isHeader)
						Spacer(minLength: 8)
						Button(showsAll ? "Hide All" : "Show All") {
							save(showsAll ? shown.subtracting(keys) : shown.union(keys))
						}
						.buttonStyle(.plain)
						.accessibilityLabel(showsAll ? "Hide all \(title)" : "Show all \(title)")
					}
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
					.padding(.top, 10)
					.padding(.bottom, 2)
					ForEach(properties) { property in
						let isOn = shown.contains(property.key)
						Button {
							save(shown.symmetricDifference([property.key]))
						} label: {
							HStack {
								Text(property.label).multilineTextAlignment(.leading)
								Spacer(minLength: 8)
								Image(systemName: "checkmark")
									.fontWeight(.semibold)
									.opacity(isOn ? 1 : 0)
									.accessibilityHidden(true)
							}
							.foregroundStyle(isOn ? .primary : .secondary)
							.frame(minHeight: 28)
							.contentShape(.rect)
						}
						.buttonStyle(.plain)
						.accessibilityAddTraits(isOn ? .isSelected : [])
					}
				}
			}
		}
		.animation(.smooth(duration: 0.2), value: shown)
		.haptic(.selection, trigger: shown)
	}

	private func save(_ keys: Set<String>) {
		tableColumns[category.rawValue] = keys.sorted()
	}
}

#if DEBUG
	private struct TableCardsPreview: View {
		@Environment(\.catalogue) private var catalogue

		var body: some View {
			HStack(alignment: .top, spacing: 20) {
				if let property = catalogue.properties.first(where: { $0.key == "geekbenchMultiCore" }) {
					let devices = catalogue.devices.filter { $0.category == "iphone" }
					TableColumnCard(
						browser: Browser(), catalogue: catalogue, category: .iphone, property: property,
						shading: TableShading(property: property, devices: devices, catalogue: catalogue),
						titleSize: CGSize(width: 106, height: 34)
					)
				}
				TableColumnsCard(catalogue: catalogue, category: .iphone)
			}
			.padding()
		}
	}

	#Preview("Cards") { TableCardsPreview().preferredColorScheme(.light) }
	#Preview("Cards, dark") { TableCardsPreview().preferredColorScheme(.dark) }
#endif
