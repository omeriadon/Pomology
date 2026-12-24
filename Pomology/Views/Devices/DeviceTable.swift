import Defaults
import Haze
import SwiftUI

/// The same table on iPhone, iPad and Mac. The native one only shows a single column on iPhone.
/// Scrolls both ways, while the names and the headers stay put. Shows the main specs until others are picked in `TableColumnsCard`.
///
/// Only the cells on screen are made. A category can have thousands, and making them all held up opening the table.
/// Lazy stacks can't do it: they'd drop the pinned names once their own place had scrolled away.
struct DeviceTable: View {
	@Environment(\.catalogue) private var catalogue
	@Default(.tableColumns) private var tableColumns
	@Default(.tableHighlights) private var highlights
	@Default(.tableUncoloured) private var uncoloured
	@Default(.units) private var units
	@ScaledMetric private var textScale = 1
	let devices: [Device]
	let category: DeviceCategory

	/// Picks the columns out here, so scrolling doesn't filter every property again.
	var body: some View {
		let columns = columns
		DeviceTableGrid(devices: devices, category: category, columns: columns, layout: layout(for: columns), shading: shading(for: columns), coloured: coloured(columns))
	}

	/// Each column is only as wide as its title and longest value need. Long ones wrap onto a second line.
	private func layout(for columns: [Property]) -> TableColumnLayout {
		let formatter = SpecFormatter(units: units, catalogue: catalogue)
		return TableColumnLayout(widths: columns.map { property in
			let id = Catalogue.columnRowID(for: property)
			let value = devices.map { TableColumnLayout.lineLength(of: formatter.compact(catalogue.row(id, for: $0)), wrappingAfter: 13) }.max() ?? 0
			let title = TableColumnLayout.lineLength(of: property.label, wrappingAfter: 8)
			// The values are monospaced. The title leaves room for its sort arrow.
			let text = max(CGFloat(value) * 7.5, CGFloat(title) * 6.6 + 14)
			return (max(44, text) * textScale + TableMetrics.padding * 2).rounded(.up)
		})
	}

	private func shading(for columns: [Property]) -> [String: TableShading] {
		Dictionary(uniqueKeysWithValues: columns.map { property in
			(property.key, TableShading(property: property, devices: devices, catalogue: catalogue))
		})
	}

	/// The columns with their colours on, by `Property.key`.
	private func coloured(_ columns: [Property]) -> Set<String> {
		guard highlights else { return [] }
		return Set(columns.filter { !uncoloured.contains(TableShading.key(for: $0, in: category)) }.map(\.key))
	}

	/// The specs picked for this kind of device. Otherwise the main ones, without any that would be empty all the way down.
	private var columns: [Property] {
		let all = catalogue.columns(for: category)
		if let picked = tableColumns[category.rawValue].map(Set.init) {
			return all.filter { picked.contains($0.key) }
		}
		return all.filter { $0.level == .simple && catalogue.isKnown($0, forAnyOf: devices) }
	}
}

private nonisolated enum TableMetrics {
	static let padding: CGFloat = 9
	/// Between the coloured cells.
	static let gap: CGFloat = 1
}

/// Where each column starts and ends.
private nonisolated struct TableColumnLayout: Equatable {
	/// One more than there are columns, as the last is where the table ends.
	private let edges: [CGFloat]

	init(widths: [CGFloat]) {
		edges = widths.reduce(into: [0]) { $0.append($0[$0.count - 1] + $1) }
	}

	func start(_ column: Int) -> CGFloat { edges[min(column, edges.count - 1)] }
	func width(_ column: Int) -> CGFloat { edges[column + 1] - edges[column] }
	func space(after column: Int) -> CGFloat { edges[edges.count - 1] - start(column) }

	/// The columns between two points, plus one on either side.
	func columns(from start: CGFloat, to end: CGFloat) -> Range<Int> {
		let count = edges.count - 1
		guard count > 0 else { return 0 ..< 0 }
		let first = max(0, (edges.lastIndex { $0 <= start } ?? 0) - 1)
		let last = min(count, (edges.firstIndex { $0 >= end } ?? count) + 1)
		return min(first, last) ..< last
	}

	/// The characters in the longest line, once text longer than `limit` has wrapped onto two.
	static func lineLength(of text: String, wrappingAfter limit: Int) -> Int {
		guard text.count > limit else { return text.count }
		let words = text.split(separator: " ").map(\.count)
		var best = text.count
		for split in words.indices.dropFirst() {
			let first = words[..<split].reduce(split - 1, +)
			best = min(best, max(first, text.count - first - 1))
		}
		return min(best, 14)
	}
}

/// How far across the table is scrolled. Kept apart from the grid, so only the headers follow it.
@Observable private final class DeviceTableScroll {
	var x: CGFloat = 0
}

private struct DeviceTableGrid: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(Browser.self) private var browser
	@Default(.units) private var units
	@ScaledMetric private var rowHeight = 34
	@ScaledMetric private var narrowNameWidth = 144
	@ScaledMetric private var wideNameWidth = 200
	@State private var visibleWidth: CGFloat = 0
	@State private var scroll = DeviceTableScroll()
	@State private var position = ScrollPosition(idType: String.self)
	/// What's on screen, plus some to spare. A guess until the table has been laid out.
	@State private var visibleRows = 0 ..< 24
	@State private var visibleColumns = 0 ..< 12
	let devices: [Device]
	let category: DeviceCategory
	let columns: [Property]
	let layout: TableColumnLayout
	/// By `Property.key`.
	let shading: [String: TableShading]
	let coloured: Set<String>

	/// Long names get more room when there's plenty.
	private var nameWidth: CGFloat { visibleWidth < 700 ? narrowNameWidth : wideNameWidth }

	var body: some View {
		let shownRows = visibleRows.clamped(to: 0 ..< devices.count)
		ScrollView {
			VStack(alignment: .leading, spacing: 0) {
				Color.clear.frame(height: CGFloat(shownRows.lowerBound) * rowHeight)
				rows(devices[shownRows])
				Color.clear.frame(height: CGFloat(devices.count - shownRows.upperBound) * rowHeight)
			}
		}
		.scrollEdgeEffectStyle(.soft, for: .bottom)
		// Hard, or half-faded values show through the titles.
		.scrollEdgeEffectStyle(.hard, for: .top)
		// Part of the bar, not the scrolling content, so rows go under it just as they do under the toolbar.
		.safeAreaBar(edge: .top, spacing: 0) {
			DeviceTableHeaderRow(
				scroll: scroll,
				category: category,
				columns: columns,
				shading: shading,
				shownColumns: shownColumns,
				nameWidth: nameWidth,
				layout: layout,
				rowHeight: rowHeight
			)
		}
		.onScrollGeometryChange(for: CGFloat.self, of: \.containerSize.width) {
			visibleWidth = $1
		}
		.onScrollGeometryChange(for: Range<Int>.self) { geometry in
			// Rows carry on under the headers and the toolbar.
			let rect = geometry.visibleRect
			return cells(from: rect.minY - geometry.contentInsets.top, to: rect.maxY, by: rowHeight)
		} action: { _, range in
			visibleRows = range
		}
		.haptic(.selection, trigger: browser.sortOrder)
	}

	private var shownColumns: Range<Int> { visibleColumns.clamped(to: 0 ..< columns.count) }

	/// The values scroll sideways under the names, which are a bar of their own.
	/// It's all inside the vertical scroll view, so dragging on the names scrolls too.
	private func rows(_ devices: ArraySlice<Device>) -> some View {
		let columnKeys = columns.map(\.key)
		return ScrollView(.horizontal) {
			VStack(alignment: .leading, spacing: 0) {
				ForEach(devices) { device in
					DeviceTableValues(
						device: device,
						columns: columns,
						tints: columns[shownColumns].map { coloured.contains($0.key) ? shading[$0.key]?.colours[device.id] : nil },
						shownColumns: shownColumns,
						units: units,
						layout: layout,
						rowHeight: rowHeight,
						visibleWidth: max(0, visibleWidth - nameWidth)
					)
					.equatable()
				}
			}
		}
		.scrollPosition($position)
		// It'd be at the end of the last row, not the bottom of the window.
		.scrollIndicators(.hidden)
		.scrollEdgeEffectStyle(.soft, for: .horizontal)
		.safeAreaBar(edge: .leading, spacing: 0) {
			VStack(spacing: 0) {
				ForEach(devices) { device in
					DeviceTableName(device: device, width: nameWidth, height: rowHeight)
				}
			}
			// The Mac draws no edge effect beside a leading bar, so the bar brings its own blur.
			.background {
				DeviceTableNameBlur(scroll: scroll, nameWidth: nameWidth)
			}
		}
		.frame(height: CGFloat(devices.count) * rowHeight)
		.onScrollGeometryChange(for: CGFloat.self) { geometry in
			geometry.contentOffset.x + geometry.contentInsets.leading
		} action: { _, x in
			scroll.x = x
		}
		.onScrollGeometryChange(for: Range<Int>.self) { geometry in
			// Columns carry on under the names.
			let start = geometry.contentOffset.x
			return layout.columns(from: start, to: start + geometry.containerSize.width + geometry.contentInsets.leading)
		} action: { _, range in
			visibleColumns = range
		}
		.animation(reduceMotion ? nil : .smooth(duration: 0.28), value: columnKeys)
		// Different columns start from the first one, at the same device.
		.onChange(of: columnKeys) { position.scrollTo(edge: .leading) }
	}
}

/// The rows between two points, plus one on either side.
private nonisolated func cells(from start: CGFloat, to end: CGFloat, by size: CGFloat) -> Range<Int> {
	guard start.isFinite, end.isFinite, size > 0 else { return 0 ..< 1 }
	let first = max(0, Int((start / size).rounded(.down)) - 1)
	let last = max(0, Int((end / size).rounded(.up)))
	return first ..< max(first, last) + 1
}

/// Blurs the values as they near the names. It reaches out past the names once there's something under them, so it can build up slowly.
private struct DeviceTableNameBlur: View {
	let scroll: DeviceTableScroll
	let nameWidth: CGFloat

	var body: some View {
		// A third of the build-up is past the names, and the rest is under them.
		let reach = min(max(0, scroll.x), Tuning.tableNameFade / 3)
		let width = nameWidth + reach
		HazeEffect(
			maskProvider: LinearGradientMaskProvider(
				startPoint: UnitPoint(x: (nameWidth - Tuning.tableNameFade * 2 / 3) / width, y: 0.5),
				endPoint: .trailing,
				startOpacity: 1,
				endOpacity: 0
			),
			maxBlurRadius: Tuning.tableNameBlur,
			scale: 0.25
		)
		.padding(.trailing, -reach)
		.allowsHitTesting(false)
		.accessibilityHidden(true)
	}
}

/// The column titles. They follow the values sideways, and slide out of sight behind Name.
private struct DeviceTableHeaderRow: View {
	let scroll: DeviceTableScroll
	let category: DeviceCategory
	let columns: [Property]
	let shading: [String: TableShading]
	let shownColumns: Range<Int>
	let nameWidth: CGFloat
	let layout: TableColumnLayout
	let rowHeight: CGFloat

	var body: some View {
		HStack(spacing: 0) {
			DeviceTableNameHeader(category: category, width: nameWidth, height: rowHeight)
			Color.clear
				.overlay(alignment: .leading) {
					HStack(spacing: 0) {
						ForEach(Array(zip(shownColumns, columns[shownColumns])), id: \.1.id) { column, property in
							if let shading = shading[property.key] {
								DeviceTableHeaderCell(
									category: category,
									property: property,
									shading: shading,
									width: layout.width(column),
									height: rowHeight
								)
							}
						}
					}
					.fixedSize()
					.offset(x: layout.start(shownColumns.lowerBound) - scroll.x)
				}
				.mask {
					TableFade().padding(.leading, -TableFade.width / 2)
				}
				.contentShape(.rect)
		}
		.frame(height: rowHeight)
		.overlay(alignment: .bottom) { Divider() }
	}
}

/// Sorts by name, beside the button that picks the columns.
private struct DeviceTableNameHeader: View {
	@Environment(Browser.self) private var browser
	@Environment(\.catalogue) private var catalogue
	let category: DeviceCategory
	let width: CGFloat
	let height: CGFloat

	var body: some View {
		let current = browser.sortOrder.first
		let order = current?.rowID == "name" ? current?.order : nil
		HStack(spacing: 0) {
			Button {
				browser.sortOrder = [SpecComparator(rowID: "name", order: order == .forward ? .reverse : .forward)]
			} label: {
				TableColumnTitle(title: String(localized: "Name"), order: order)
					.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
					.contentShape(.rect)
			}
			.buttonStyle(.plain)
			TableCardButton {
				Image(systemName: "slider.horizontal.3")
					.font(.subheadline.weight(.semibold))
					.frame(width: 36, height: height)
					.contentShape(.rect)
					.accessibilityLabel("Columns")
			} card: {
				TableColumnsCard(catalogue: catalogue, category: category)
			}
			.help("Columns")
		}
		.padding(.leading, 16)
		.frame(width: width, height: height)
	}
}

/// A column's title, which opens into its sorting and colours.
private struct DeviceTableHeaderCell: View {
	@Environment(Browser.self) private var browser
	@Environment(\.catalogue) private var catalogue
	let category: DeviceCategory
	let property: Property
	let shading: TableShading
	let width: CGFloat
	let height: CGFloat

	var body: some View {
		let current = browser.sortOrder.first
		let order = current?.rowID == Catalogue.columnRowID(for: property) ? current?.order : nil
		let size = CGSize(width: width - TableMetrics.padding * 2, height: height)
		TableCardButton(pop: 0.3) {
			TableColumnTitle(title: property.label, order: order)
				.frame(width: size.width, height: size.height, alignment: .leading)
				.contentShape(.rect)
				.accessibilityHint("Shows its sorting and colours")
		} card: {
			TableColumnCard(
				browser: browser,
				catalogue: catalogue,
				category: category,
				property: property,
				shading: shading,
				titleSize: size
			)
		}
		.cell(width: width, height: height)
	}
}

private struct DeviceTableName: View {
	@ScaledMetric private var textSize = 12.5
	let device: Device
	let width: CGFloat
	let height: CGFloat

	var body: some View {
		RouteLink(route: .device(device.id)) {
			Text(device.name)
				.font(.system(size: textSize, weight: .semibold))
				.lineLimit(2)
				.minimumScaleFactor(0.8)
				.multilineTextAlignment(.leading)
				// In line with the page's margin.
				.padding(.leading, 16 - TableMetrics.padding)
				.cell(width: width, height: height)
		}
		.buttonStyle(.plain)
		.contextMenu { DeviceActions(device: device) }
		.background(alignment: .bottom) { Divider().opacity(0.5) }
	}
}

private struct DeviceTableValues: View, Equatable {
	@Environment(\.catalogue) private var catalogue
	let device: Device
	let columns: [Property]
	/// One for each of the shown columns.
	let tints: [TableColour?]
	let shownColumns: Range<Int>
	let units: UnitSystem
	let layout: TableColumnLayout
	let rowHeight: CGFloat
	let visibleWidth: CGFloat

	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.device.id == rhs.device.id
			&& lhs.tints == rhs.tints
			&& lhs.shownColumns == rhs.shownColumns
			&& lhs.units == rhs.units
			&& lhs.layout == rhs.layout
			&& lhs.rowHeight == rhs.rowHeight
			&& lhs.visibleWidth == rhs.visibleWidth
			&& lhs.columns.count == rhs.columns.count
			&& lhs.columns[lhs.shownColumns].map(\.key) == rhs.columns[rhs.shownColumns].map(\.key)
	}

	var body: some View {
		HStack(spacing: 0) {
			// Holds open the space of the columns that are scrolled off to either side.
			Color.clear.frame(width: layout.start(shownColumns.lowerBound), height: rowHeight)
			ForEach(Array(zip(shownColumns, tints)), id: \.0) { column, tint in
				let property = columns[column]
				DeviceTableCell(
					deviceName: device.name,
					label: property.label,
					row: catalogue.row(Catalogue.columnRowID(for: property), for: device),
					units: units,
					tint: tint,
					width: layout.width(column),
					height: rowHeight
				)
				.equatable()
			}
			Color.clear.frame(width: layout.space(after: shownColumns.upperBound), height: rowHeight)
		}
		// As wide as the window even when the table isn't, without making it scroll sideways.
		.background(alignment: .bottomLeading) { Divider().opacity(0.5).frame(minWidth: visibleWidth) }
	}
}

/// One device's value for one spec. Skipped while scrolling, as it's the same wherever it is.
private struct DeviceTableCell: View, Equatable {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.colorScheme) private var colorScheme
	/// The same on every device, or the iPhone's bigger text would undo the tight columns.
	@ScaledMetric private var textSize = 12
	let deviceName: String
	let label: String
	let row: SpecRow?
	let units: UnitSystem
	let tint: TableColour?
	let width: CGFloat
	let height: CGFloat

	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.deviceName == rhs.deviceName && lhs.row?.id == rhs.row?.id && lhs.row?.spec == rhs.row?.spec
			&& lhs.label == rhs.label && lhs.tint == rhs.tint && lhs.units == rhs.units && lhs.width == rhs.width && lhs.height == rhs.height
	}

	var body: some View {
		let formatter = SpecFormatter(units: units, catalogue: catalogue)
		let plain = formatter.plain(row)
		Text(verbatim: formatter.compact(row))
			.font(.system(size: textSize, design: .monospaced))
			// Dimmed when there's nothing there, so what a device does have stands out.
			.foregroundStyle(tint == nil && (row?.isKnown != true || row?.value.bool == false) ? .tertiary : .primary)
			.lineLimit(2)
			.minimumScaleFactor(0.8)
			.cell(width: width, height: height)
			.background {
				if let tint {
					RoundedRectangle(cornerRadius: 5, style: .continuous)
						.fill(tint.colour.opacity(colorScheme == .dark ? Tuning.tableTintDark : Tuning.tableTintLight))
						.padding(TableMetrics.gap)
						.transition(.opacity)
				}
			}
			.animation(.smooth(duration: 0.28), value: tint)
			.help(plain)
			.accessibilityLabel("\(deviceName), \(label): \(plain)")
	}
}

private extension View {
	func cell(width: CGFloat, height: CGFloat) -> some View {
		padding(.horizontal, TableMetrics.padding)
			.frame(width: width, height: height, alignment: .leading)
			.contentShape(.rect)
	}
}

/// Solid, apart from fading in at the leading edge.
private struct TableFade: View {
	static let width: CGFloat = 14

	var body: some View {
		HStack(spacing: 0) {
			LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
				.frame(width: Self.width)
			Rectangle()
		}
	}
}

#if DEBUG
	private struct DeviceTablePreview: View {
		@Environment(\.catalogue) private var catalogue
		@State private var browser = Browser()
		var category = DeviceCategory.iphone

		var body: some View {
			NavigationStack {
				DeviceTable(devices: browser.results(in: catalogue, category: category), category: category)
					.navigationTitle(category.title)
					.toolbarTitleDisplayMode(.inline)
			}
			.environment(browser)
		}
	}

	#Preview("Phone", traits: .fixedLayout(width: 393, height: 800)) {
		DeviceTablePreview().preferredColorScheme(.light)
	}

	#Preview("Phone, dark", traits: .fixedLayout(width: 393, height: 800)) {
		DeviceTablePreview().preferredColorScheme(.dark)
	}

	#Preview("Mac", traits: .fixedLayout(width: 1100, height: 700)) {
		DeviceTablePreview(category: .mac).preferredColorScheme(.light)
	}

	#Preview("Mac, dark", traits: .fixedLayout(width: 1100, height: 700)) {
		DeviceTablePreview(category: .mac).preferredColorScheme(.dark)
	}
#endif
