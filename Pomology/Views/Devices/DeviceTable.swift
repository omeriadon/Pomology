import Defaults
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
	@Default(.tableStyles) private var styles
	let devices: [Device]
	let category: DeviceCategory

	/// Picks the columns out here, so scrolling doesn't filter every property again.
	var body: some View {
		let columns = columns
		DeviceTableGrid(devices: devices, category: category, columns: columns, shading: shading(for: columns), highlights: highlights)
	}

	private func shading(for columns: [Property]) -> [String: TableShading] {
		Dictionary(uniqueKeysWithValues: columns.map { property in
			let style = styles[TableColumnStyle.key(for: property, in: category)]
			return (property.key, TableShading(property: property, devices: devices, style: style, catalogue: catalogue))
		})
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

/// How far across the table is scrolled. Kept apart from the grid, so only the headers follow it.
@Observable private final class DeviceTableScroll {
	var x: CGFloat = 0
}

private struct DeviceTableGrid: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(Browser.self) private var browser
	@Default(.units) private var units
	@ScaledMetric private var rowHeight = 46
	@ScaledMetric private var narrowNameWidth = 150
	@ScaledMetric private var wideNameWidth = 210
	@ScaledMetric private var columnWidth = 122
	@State private var visibleWidth: CGFloat = 0
	@State private var scroll = DeviceTableScroll()
	@State private var position = ScrollPosition(idType: String.self)
	/// What's on screen, plus some to spare. A guess until the table has been laid out.
	@State private var visible = CellRange(rows: 0 ..< 24, columns: 0 ..< 12)
	let devices: [Device]
	let category: DeviceCategory
	let columns: [Property]
	/// By `Property.key`.
	let shading: [String: TableShading]
	let highlights: Bool

	/// Long names get more room when there's plenty.
	private var nameWidth: CGFloat { visibleWidth < 700 ? narrowNameWidth : wideNameWidth }

	var body: some View {
		let shownColumns = visible.columns.clamped(to: 0 ..< columns.count)
		let shownRows = visible.rows.clamped(to: 0 ..< devices.count)
		let columnKeys = columns.map(\.key)
		ScrollView([.horizontal, .vertical]) {
			VStack(alignment: .leading, spacing: 0) {
				Color.clear.frame(height: CGFloat(shownRows.lowerBound) * rowHeight)
				ForEach(devices[shownRows]) { device in
					DeviceTableDataRow(
						device: device,
						columns: columns,
						tints: columns[shownColumns].map { highlights ? shading[$0.key]?.colours[device.id] : nil },
						shownColumns: shownColumns,
						units: units,
						nameWidth: nameWidth,
						columnWidth: columnWidth,
						rowHeight: rowHeight,
						visibleWidth: visibleWidth
					)
					.equatable()
				}
				Color.clear.frame(height: CGFloat(devices.count - shownRows.upperBound) * rowHeight)
			}
		}
		.scrollPosition($position)
		.scrollEdgeEffectStyle(.soft, for: [.horizontal, .bottom])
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
				columnWidth: columnWidth,
				rowHeight: rowHeight
			)
		}
		.onScrollGeometryChange(for: CGFloat.self, of: \.containerSize.width) {
			visibleWidth = $1
		}
		.onScrollGeometryChange(for: CGFloat.self) { geometry in
			geometry.contentOffset.x + geometry.contentInsets.leading
		} action: { _, x in
			scroll.x = x
		}
		.onScrollGeometryChange(for: CellRange.self) { geometry in
			// Rows carry on under the headers and the toolbar.
			var rect = geometry.visibleRect
			rect.origin.y -= geometry.contentInsets.top
			rect.size.height += geometry.contentInsets.top
			return CellRange(showing: rect, nameWidth: nameWidth, columnWidth: columnWidth, rowHeight: rowHeight)
		} action: { _, range in
			visible = range
		}
		.defaultScrollAnchor(.topLeading)
		.animation(reduceMotion ? nil : .smooth(duration: 0.28), value: columnKeys)
		// Different columns start from the first one, at the same device.
		.onChange(of: columnKeys) { position.scrollTo(x: 0) }
		.haptic(.selection, trigger: browser.sortOrder)
	}
}

/// The column titles. They follow the table sideways, and slide out of sight behind Name.
private struct DeviceTableHeaderRow: View {
	let scroll: DeviceTableScroll
	let category: DeviceCategory
	let columns: [Property]
	let shading: [String: TableShading]
	let shownColumns: Range<Int>
	let nameWidth: CGFloat
	let columnWidth: CGFloat
	let rowHeight: CGFloat

	var body: some View {
		HStack(spacing: 0) {
			DeviceTableNameHeader(category: category, width: nameWidth, height: rowHeight)
			Color.clear
				.overlay(alignment: .leading) {
					HStack(spacing: 0) {
						ForEach(columns[shownColumns]) { property in
							if let shading = shading[property.key] {
								DeviceTableHeaderCell(
									category: category,
									property: property,
									shading: shading,
									width: columnWidth,
									height: rowHeight
								)
							}
						}
					}
					.fixedSize()
					.offset(x: CGFloat(shownColumns.lowerBound) * columnWidth - max(0, scroll.x))
				}
				.clipped()
				.contentShape(.rect)
		}
		// Pulled past the start, the whole table moves together.
		.offset(x: max(0, -scroll.x))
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
		.padding(.trailing, 4)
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
		let size = CGSize(width: width - 16, height: height)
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

private struct DeviceTableDataRow: View, Equatable {
	@Environment(\.catalogue) private var catalogue
	let device: Device
	let columns: [Property]
	/// One for each of the shown columns.
	let tints: [TableColour?]
	let shownColumns: Range<Int>
	let units: UnitSystem
	let nameWidth: CGFloat
	let columnWidth: CGFloat
	let rowHeight: CGFloat
	let visibleWidth: CGFloat

	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.device.id == rhs.device.id
			&& lhs.tints == rhs.tints
			&& lhs.shownColumns == rhs.shownColumns
			&& lhs.units == rhs.units
			&& lhs.nameWidth == rhs.nameWidth
			&& lhs.columnWidth == rhs.columnWidth
			&& lhs.rowHeight == rhs.rowHeight
			&& lhs.visibleWidth == rhs.visibleWidth
			&& lhs.columns.count == rhs.columns.count
			&& lhs.columns[lhs.shownColumns].map(\.key) == rhs.columns[rhs.shownColumns].map(\.key)
	}

	var body: some View {
		DeviceTableRow(nameWidth: nameWidth, columnWidth: columnWidth, rowHeight: rowHeight, shownColumns: shownColumns, totalColumns: columns.count) {
			RouteLink(route: .device(device.id)) {
				Text(device.name)
					.font(.subheadline.weight(.semibold))
					.lineLimit(2)
					.minimumScaleFactor(0.8)
					.multilineTextAlignment(.leading)
					.cell(width: nameWidth, height: rowHeight)
			}
			.buttonStyle(.plain)
			.contextMenu { DeviceActions(device: device) }
		} values: {
			ForEach(Array(zip(columns[shownColumns], tints)), id: \.0.id) { property, tint in
				DeviceTableCell(
					deviceName: device.name,
					label: property.label,
					row: catalogue.row(Catalogue.columnRowID(for: property), for: device),
					units: units,
					tint: tint,
					width: columnWidth,
					height: rowHeight
				)
				.equatable()
			}
		}
		// As wide as the window even when the table isn't, without making it scroll sideways.
		.overlay(alignment: .bottomLeading) { Divider().frame(minWidth: visibleWidth) }
	}
}

/// Pinned leading column beside horizontally windowed value columns.
private struct DeviceTableRow<Name: View, Values: View>: View {
	let nameWidth: CGFloat
	let columnWidth: CGFloat
	let rowHeight: CGFloat
	let shownColumns: Range<Int>
	let totalColumns: Int
	@ViewBuilder let name: Name
	@ViewBuilder let values: Values

	var body: some View {
		HStack(spacing: 0) {
			name
				.pinnedToLeading()
				.zIndex(1)
			HStack(spacing: 0) {
				// Holds open the space of the columns that are scrolled off to either side.
				Color.clear.frame(width: CGFloat(shownColumns.lowerBound) * columnWidth, height: rowHeight)
				values
				Color.clear.frame(width: CGFloat(totalColumns - shownColumns.upperBound) * columnWidth, height: rowHeight)
			}
			.hidden(underLeading: nameWidth)
		}
	}
}

/// The rows and columns to make.
private struct CellRange: Equatable {
	var rows: Range<Int>
	var columns: Range<Int>

	init(rows: Range<Int>, columns: Range<Int>) {
		self.rows = rows
		self.columns = columns
	}

	nonisolated init(showing rect: CGRect, nameWidth: CGFloat, columnWidth: CGFloat, rowHeight: CGFloat) {
		/// What's between two points, plus one on either side.
		func range(from start: CGFloat, to end: CGFloat, by size: CGFloat) -> Range<Int> {
			guard start.isFinite, end.isFinite, size > 0 else { return 0 ..< 1 }
			let first = max(0, Int((start / size).rounded(.down)) - 1)
			let last = max(0, Int((end / size).rounded(.up)))
			return first ..< max(first, last) + 1
		}
		rows = range(from: rect.minY, to: rect.maxY, by: rowHeight)
		columns = range(from: rect.minX, to: rect.maxX - nameWidth, by: columnWidth)
	}
}

/// One device's value for one spec. Skipped while scrolling, as it's the same wherever it is.
private struct DeviceTableCell: View, Equatable {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.colorScheme) private var colorScheme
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
			.font(.subheadline.monospaced())
			// Dimmed when there's nothing there, so what a device does have stands out.
			.foregroundStyle(tint == nil && (row?.isKnown != true || row?.value.bool == false) ? .tertiary : .primary)
			.lineLimit(2)
			.minimumScaleFactor(0.8)
			.cell(width: width, height: height)
			.background {
				if let tint {
					tint.colour.opacity(colorScheme == .dark ? Tuning.tableTintDark : Tuning.tableTintLight)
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
		padding(.leading, 16)
			.frame(width: width, height: height, alignment: .leading)
			.contentShape(.rect)
	}

	func pinnedToLeading() -> some View {
		visualEffect { content, proxy in
			content.offset(x: max(0, -proxy.frame(in: .scrollView).minX))
		}
	}

	/// The pinned names have no background, so the window shows through them.
	/// Whatever scrolls under them is clipped away instead.
	func hidden(underLeading width: CGFloat) -> some View {
		mask {
			Rectangle().visualEffect { content, proxy in
				content.offset(x: max(0, width - proxy.frame(in: .scrollView).minX))
			}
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
