import SwiftUI

/// The same table on iPhone, iPad and Mac. The native one only shows a single column on iPhone.
/// Scrolls both ways, while the names and the headers stay put.
struct DeviceTable: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@AppStorage(Setting.showsAdvanced) private var showsAdvanced = false
	@AppStorage(Setting.units) private var units = UnitSystem.metric
	@ScaledMetric private var rowHeight = 46
	@ScaledMetric private var columnWidth = 122
	let devices: [Device]

	var body: some View {
		let columns = catalogue.columns.filter { showsAdvanced || $0.level == .simple }
		let formatter = SpecFormatter(units: units, catalogue: catalogue)
		ScrollView([.horizontal, .vertical]) {
			VStack(alignment: .leading, spacing: 0) {
				HStack(spacing: 0) {
					header("Name", id: "name")
						.pinned(.horizontal)
						.zIndex(1)
					ForEach(columns) { header($0.label, id: Catalogue.columnRowID(for: $0)) }
				}
				.pinned(.vertical)
				.zIndex(1)

				ForEach(devices) { device in
					Divider()
					HStack(spacing: 0) {
						name(device)
							.pinned(.horizontal)
							.zIndex(1)
						ForEach(columns) { value($0, for: device, formatter: formatter) }
					}
				}
			}
		}
		.defaultScrollAnchor(.topLeading)
		.haptic(.selection, trigger: browser.sortOrder)
	}

	private func name(_ device: Device) -> some View {
		NavigationLink(value: Route.device(device.id)) {
			Text(device.name)
				.font(.subheadline.weight(.semibold))
				.lineLimit(2)
				.cell(width: columnWidth, height: rowHeight)
		}
		.buttonStyle(.plain)
		.contextMenu { DeviceActions(device: device) }
	}

	private func value(_ property: Property, for device: Device, formatter: SpecFormatter) -> some View {
		let row = catalogue.row(Catalogue.columnRowID(for: property), for: device)
		return formatter.text(row)
			.font(.subheadline)
			.lineLimit(2)
			.minimumScaleFactor(0.8)
			.cell(width: columnWidth, height: rowHeight)
			.help(formatter.plain(row))
			.accessibilityLabel("\(device.name), \(property.label): \(formatter.plain(row))")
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

	/// Keeps a view at the leading or top edge while everything else scrolls under it.
	func pinned(_ axis: Axis) -> some View {
		background(.bar)
			.visualEffect { content, proxy in
				let frame = proxy.frame(in: .scrollView)
				return content.offset(
					x: axis == .horizontal ? max(0, -frame.minX) : 0,
					y: axis == .vertical ? max(0, -frame.minY) : 0
				)
			}
	}
}
