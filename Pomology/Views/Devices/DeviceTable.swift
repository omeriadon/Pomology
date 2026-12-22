import Defaults
import SwiftUI

/// The same table on iPhone, iPad and Mac. The native one only shows a single column on iPhone.
/// Scrolls both ways, while the names and the headers stay put.
///
/// Only the cells on screen are made. A category can have thousands, and making them all held up opening the table.
/// Lazy stacks can't do it: they'd drop the pinned names and headers once their own place had scrolled away.
struct DeviceTable: View {
	@Environment(\.catalogue) private var catalogue
	@SpecVisibilitySetting private var specVisibility
	let devices: [Device]
	let category: DeviceCategory

	/// Picks the columns out here, so scrolling doesn't filter every property again.
	var body: some View {
		DeviceTableGrid(devices: devices, columns: catalogue.columns(for: category).filter { specVisibility.isVisible($0) })
	}
}

private struct DeviceTableGrid: View {
	@Environment(Browser.self) private var browser
	@Default(.units) private var units
	@ScaledMetric private var rowHeight = 46
	@ScaledMetric private var columnWidth = 122
	@State private var visibleWidth: CGFloat = 0
	/// What's on screen, plus some to spare. A guess until the table has been laid out.
	@State private var visible = CellRange(rows: 0 ..< 24, columns: 0 ..< 12)
	let devices: [Device]
	let columns: [Property]

	var body: some View {
		let shownColumns = visible.columns.clamped(to: 0 ..< columns.count)
		let shownRows = visible.rows.clamped(to: 0 ..< devices.count)
		ScrollView([.horizontal, .vertical]) {
			VStack(alignment: .leading, spacing: 0) {
				DeviceTableHeaderRow(
					columns: columns,
					shownColumns: shownColumns,
					headerWidth: headerWidth,
					columnWidth: columnWidth,
					rowHeight: rowHeight
				)
				.equatable()
				Color.clear.frame(height: CGFloat(shownRows.lowerBound) * rowHeight)
				ForEach(devices[shownRows]) { device in
					DeviceTableDataRow(
						device: device,
						columns: columns,
						shownColumns: shownColumns,
						units: units,
						columnWidth: columnWidth,
						rowHeight: rowHeight,
						visibleWidth: visibleWidth
					)
					.equatable()
				}
				Color.clear.frame(height: CGFloat(devices.count - shownRows.upperBound) * rowHeight)
			}
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
		.onScrollGeometryChange(for: CGFloat.self, of: \.containerSize.width) {
			visibleWidth = $1
		}
		.onScrollGeometryChange(for: CellRange.self) { geometry in
			// Rows carry on under the toolbar.
			var rect = geometry.visibleRect
			rect.origin.y -= geometry.contentInsets.top
			rect.size.height += geometry.contentInsets.top
			return CellRange(showing: rect, columnWidth: columnWidth, rowHeight: rowHeight)
		} action: { _, range in
			visible = range
		}
		.defaultScrollAnchor(.topLeading)
		.haptic(.selection, trigger: browser.sortOrder)
	}

	private var headerWidth: CGFloat { max(0, visibleWidth - 16) }
}

private struct DeviceTableHeaderRow: View, Equatable {
	let columns: [Property]
	let shownColumns: Range<Int>
	let headerWidth: CGFloat
	let columnWidth: CGFloat
	let rowHeight: CGFloat

	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.shownColumns == rhs.shownColumns
			&& lhs.headerWidth == rhs.headerWidth
			&& lhs.columnWidth == rhs.columnWidth
			&& lhs.rowHeight == rhs.rowHeight
			&& lhs.columns.count == rhs.columns.count
			&& lhs.columns[lhs.shownColumns].map(\.key) == rhs.columns[rhs.shownColumns].map(\.key)
	}

	var body: some View {
		DeviceTableRow(columnWidth: columnWidth, rowHeight: rowHeight, shownColumns: shownColumns, totalColumns: columns.count) {
			DeviceTableHeaderCell(title: "Name", id: "name", width: columnWidth, height: rowHeight)
		} values: {
			ForEach(columns[shownColumns]) { property in
				DeviceTableHeaderCell(
					title: property.label,
					id: Catalogue.columnRowID(for: property),
					width: columnWidth,
					height: rowHeight
				)
			}
		}
		// Titles are cut off at the edge of the glass, not the window's.
		.mask(alignment: .leading) {
			Rectangle()
				.frame(width: headerWidth)
				.padding(.horizontal, 8)
				.pinnedToLeading()
		}
		.background(alignment: .leading) {
			Color.clear
				.frame(width: headerWidth)
				.glassEffect(in: .rect(cornerRadius: 18))
				.padding(.horizontal, 8)
				.pinnedToLeading()
		}
		.pinnedToTop()
		.zIndex(1)
	}
}

private struct DeviceTableHeaderCell: View {
	@Environment(Browser.self) private var browser
	let title: String
	let id: String
	let width: CGFloat
	let height: CGFloat

	var body: some View {
		let current = browser.sortOrder.first
		let isSorted = current?.rowID == id
		Button {
			let order: SortOrder = isSorted && current?.order == .forward ? .reverse : .forward
			browser.sortOrder = [SpecComparator(rowID: id, order: order)]
		} label: {
			HStack(spacing: 3) {
				Text(title).lineLimit(2).multilineTextAlignment(.leading)
				if isSorted {
					Image(systemName: current?.order == .forward ? "chevron.up" : "chevron.down")
						.imageScale(.small)
						.accessibilityLabel(current?.order == .forward ? "Ascending" : "Descending")
				}
			}
			.font(.caption.weight(.semibold))
			.foregroundStyle(isSorted ? .primary : .secondary)
			.cell(width: width, height: height)
		}
		.buttonStyle(.plain)
	}
}

private struct DeviceTableDataRow: View, Equatable {
	@Environment(\.catalogue) private var catalogue
	let device: Device
	let columns: [Property]
	let shownColumns: Range<Int>
	let units: UnitSystem
	let columnWidth: CGFloat
	let rowHeight: CGFloat
	let visibleWidth: CGFloat

	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.device.id == rhs.device.id
			&& lhs.shownColumns == rhs.shownColumns
			&& lhs.units == rhs.units
			&& lhs.columnWidth == rhs.columnWidth
			&& lhs.rowHeight == rhs.rowHeight
			&& lhs.visibleWidth == rhs.visibleWidth
			&& lhs.columns.count == rhs.columns.count
			&& lhs.columns[lhs.shownColumns].map(\.key) == rhs.columns[rhs.shownColumns].map(\.key)
	}

	var body: some View {
		DeviceTableRow(columnWidth: columnWidth, rowHeight: rowHeight, shownColumns: shownColumns, totalColumns: columns.count) {
			RouteLink(route: .device(device.id)) {
				HStack(spacing: 6) {
					Text(device.name)
						.font(.subheadline.weight(.semibold))
						.lineLimit(2)
					Spacer(minLength: 0)
					Image(systemName: "chevron.right")
						.font(.caption2.weight(.semibold))
						.foregroundStyle(.tertiary)
						.accessibilityHidden(true)
				}
				.cell(width: columnWidth, height: rowHeight)
			}
			.buttonStyle(.plain)
			.contextMenu { DeviceActions(device: device) }
		} values: {
			ForEach(columns[shownColumns]) { property in
				DeviceTableCell(
					deviceName: device.name,
					label: property.label,
					row: catalogue.row(Catalogue.columnRowID(for: property), for: device),
					units: units,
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
			.hidden(underLeading: columnWidth)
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

	nonisolated init(showing rect: CGRect, columnWidth: CGFloat, rowHeight: CGFloat) {
		/// What's between two points, plus one on either side.
		func range(from start: CGFloat, to end: CGFloat, by size: CGFloat) -> Range<Int> {
			guard start.isFinite, end.isFinite, size > 0 else { return 0 ..< 1 }
			// Less one, as the first row is the header and the first column is the names.
			let first = max(0, Int((start / size).rounded(.down)) - 2)
			let last = Int((end / size).rounded(.up))
			return first ..< max(first, last) + 1
		}
		rows = range(from: rect.minY, to: rect.maxY, by: rowHeight)
		columns = range(from: rect.minX, to: rect.maxX, by: columnWidth)
	}
}

/// One device's value for one spec. Skipped while scrolling, as it's the same wherever it is.
private struct DeviceTableCell: View, Equatable {
	@Environment(\.catalogue) private var catalogue
	let deviceName: String
	let label: String
	let row: SpecRow?
	let units: UnitSystem
	let width: CGFloat
	let height: CGFloat

	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.deviceName == rhs.deviceName && lhs.row?.id == rhs.row?.id && lhs.row?.spec == rhs.row?.spec
			&& lhs.label == rhs.label && lhs.units == rhs.units && lhs.width == rhs.width && lhs.height == rhs.height
	}

	var body: some View {
		let (text, plain) = SpecFormatter(units: units, catalogue: catalogue).textAndPlain(row)
		text
			.font(.subheadline)
			.lineLimit(2)
			.minimumScaleFactor(0.8)
			.cell(width: width, height: height)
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

	func pinnedToTop() -> some View {
		visualEffect { content, proxy in
			content.offset(y: max(0, -proxy.frame(in: .scrollView).minY))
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
