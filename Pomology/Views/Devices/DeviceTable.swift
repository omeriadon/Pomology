import Defaults
import SwiftUI

/// The same table on iPhone, iPad and Mac. The native one only shows a single column on iPhone.
/// Scrolls both ways, while the names and the headers stay put.
struct DeviceTable: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Default(.showsAdvanced) private var showsAdvanced
	@Default(.units) private var units
	@ScaledMetric private var rowHeight = 46
	@ScaledMetric private var columnWidth = 122
	@State private var visibleWidth: CGFloat = 0
	let groups: [DeviceGroup]
	let category: DeviceCategory

	var body: some View {
		let columns = catalogue.columns(for: category).filter { showsAdvanced || $0.level == .simple }
		let formatter = SpecFormatter(units: units, catalogue: catalogue)
		ScrollView([.horizontal, .vertical]) {
			VStack(alignment: .leading, spacing: 0) {
				row {
					header("Name", id: "name")
				} values: {
					ForEach(columns) { header($0.label, id: Catalogue.columnRowID(for: $0)) }
				}
				.pinnedToTop()
				.zIndex(1)

				ForEach(groups) { group in
					row {
						name(group)
					} values: {
						ForEach(columns) { value($0, for: group, formatter: formatter) }
					}
					.hidden(underTop: rowHeight, overhang: visibleWidth)
				}
			}
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
		.keepsScrollPosition("root.table.\(category.rawValue)")
		.onScrollGeometryChange(for: CGFloat.self, of: \.containerSize.width) {
			visibleWidth = $1
		}
		.defaultScrollAnchor(.topLeading)
		.haptic(.selection, trigger: browser.sortOrder)
	}

	private func row(@ViewBuilder name: () -> some View, @ViewBuilder values: () -> some View) -> some View {
		HStack(spacing: 0) {
			name()
				.pinnedToLeading()
				.zIndex(1)
			HStack(spacing: 0, content: values)
				.hidden(underLeading: columnWidth)
		}
		// As wide as the window even when the table isn't, without making it scroll sideways.
		.overlay(alignment: .bottomLeading) { Divider().frame(minWidth: visibleWidth) }
	}

	private func name(_ group: DeviceGroup) -> some View {
		RouteLink(route: .device(group.primary.id)) {
			Text(group.name)
				.font(.subheadline.weight(.semibold))
				.lineLimit(2)
				.cell(width: columnWidth, height: rowHeight)
		}
		.buttonStyle(.plain)
		.contextMenu { DeviceActions(group: group) }
	}

	private func value(_ property: Property, for group: DeviceGroup, formatter: SpecFormatter) -> some View {
		let rowID = Catalogue.columnRowID(for: property)
		let plain = formatter.plain(rowID: rowID, for: group)
		return formatter.text(rowID: rowID, for: group)
			.font(.subheadline)
			.lineLimit(2)
			.minimumScaleFactor(0.8)
			.cell(width: columnWidth, height: rowHeight)
			.help(plain)
			.accessibilityLabel("\(group.name), \(property.label): \(plain)")
	}

	private func header(_ title: String, id: String) -> some View {
		let current = browser.sortOrder.first
		let isSorted = current?.rowID == id
		return Button {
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
			.cell(width: columnWidth, height: rowHeight)
		}
		.buttonStyle(.plain)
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

	/// The pinned names and headers have no background, so the window shows through them.
	/// Whatever scrolls under them is clipped away instead.
	func hidden(underLeading width: CGFloat) -> some View {
		mask {
			Rectangle().visualEffect { content, proxy in
				content.offset(x: max(0, width - proxy.frame(in: .scrollView).minX))
			}
		}
	}

	func hidden(underTop height: CGFloat, overhang: CGFloat) -> some View {
		mask {
			Rectangle().padding(.trailing, -overhang).visualEffect { content, proxy in
				content.offset(y: max(0, height - proxy.frame(in: .scrollView).minY))
			}
		}
	}
}
