import SwiftData
import SwiftUI

struct DeviceTable: View {
	@Environment(\.catalogue) private var catalogue
	@AppStorage(Setting.showsAdvanced) private var showsAdvanced = false
	let devices: [Device]
	#if os(iOS)
	@Environment(\.horizontalSizeClass) private var sizeClass
	#endif

	var body: some View {
		let columns = catalogue.columns.filter { showsAdvanced || $0.level == .simple }
		#if os(iOS)
		if sizeClass == .compact {
			CompactTable(devices: devices, columns: columns)
		} else {
			WideTable(devices: devices, columns: columns)
		}
		#else
		WideTable(devices: devices, columns: columns)
		#endif
	}
}

/// The native table. Right-click a header to hide or reorder columns.
private struct WideTable: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.openWindow) private var openWindow
	@Environment(Browser.self) private var browser
	@AppStorage(Setting.units) private var units = UnitSystem.metric
	@AppStorage("tableColumns") private var customization = TableColumnCustomization<Device>()
	@State private var selection: Set<String> = []
	let devices: [Device]
	let columns: [Property]

	var body: some View {
		@Bindable var browser = browser
		let formatter = SpecFormatter(units: units, catalogue: catalogue)
		Table(of: Device.self, selection: $selection, sortOrder: $browser.sortOrder, columnCustomization: $customization) {
			TableColumn("Name", sortUsing: SpecComparator(rowID: "name")) { device in
				NavigationLink(value: Route.device(device.id)) {
					Text(device.name).fontWeight(.medium)
				}
				.buttonStyle(.plain)
			}
			.width(min: 140, ideal: 170)
			.customizationID("name")
			.disabledCustomizationBehavior(.visibility)

			TableColumnForEach(columns) { property in
				let id = Catalogue.columnRowID(for: property)
				TableColumn(property.label, sortUsing: SpecComparator(rowID: id)) { device in
					formatter.text(catalogue.row(id, for: device))
						.help(formatter.plain(catalogue.row(id, for: device)))
				}
				.width(min: 80, ideal: 120)
				.customizationID(id)
			}
		} rows: {
			ForEach(devices) { TableRow($0) }
		}
		.scrollContentBackground(.hidden)
		#if os(macOS)
		.alternatingRowBackgrounds(.disabled)
		#endif
		.contextMenu(forSelectionType: String.self) { ids in
			if ids.count == 1, let device = ids.first.flatMap(catalogue.device) {
				DeviceActions(device: device)
			}
		} primaryAction: { ids in
			#if os(macOS)
			for id in ids { openWindow(id: "device", value: id) }
			#endif
		}
	}
}

#if os(iOS)
/// iPhone's own table, because the native one only shows a single column there.
/// Names stay put while the specs scroll sideways.
private struct CompactTable: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@AppStorage(Setting.units) private var units = UnitSystem.metric
	@ScaledMetric private var rowHeight = 46
	@ScaledMetric private var columnWidth = 122
	let devices: [Device]
	let columns: [Property]

	var body: some View {
		let formatter = SpecFormatter(units: units, catalogue: catalogue)
		ScrollView {
			HStack(alignment: .top, spacing: 0) {
				VStack(alignment: .leading, spacing: 0) {
					header("Name", id: "name")
					ForEach(devices) { device in
						Divider()
						NavigationLink(value: Route.device(device.id)) {
							Text(device.name)
								.font(.subheadline.weight(.semibold))
								.lineLimit(2)
								.frame(maxWidth: .infinity, minHeight: rowHeight, maxHeight: rowHeight, alignment: .leading)
								.contentShape(.rect)
						}
						.buttonStyle(.plain)
						.contextMenu { DeviceActions(device: device) }
					}
				}
				.frame(width: columnWidth)
				.padding(.leading)

				Divider()

				ScrollView(.horizontal) {
					LazyHStack(alignment: .top, spacing: 0) {
						ForEach(columns) { property in
							column(property, formatter: formatter)
						}
					}
				}
			}
		}
	}

	private func column(_ property: Property, formatter: SpecFormatter) -> some View {
		let id = Catalogue.columnRowID(for: property)
		return VStack(alignment: .leading, spacing: 0) {
			header(property.label, id: id)
			ForEach(devices) { device in
				Divider()
				formatter.text(catalogue.row(id, for: device))
					.font(.subheadline)
					.lineLimit(2)
					.minimumScaleFactor(0.8)
					.frame(maxWidth: .infinity, minHeight: rowHeight, maxHeight: rowHeight, alignment: .leading)
					.accessibilityLabel("\(device.name), \(property.label): \(formatter.plain(catalogue.row(id, for: device)))")
			}
		}
		.padding(.leading, 10)
		.frame(width: columnWidth)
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
			.frame(maxWidth: .infinity, minHeight: rowHeight, maxHeight: rowHeight, alignment: .leading)
			.contentShape(.rect)
		}
		.buttonStyle(.plain)
		.haptic(.selection, trigger: browser.sortOrder)
	}
}
#endif
