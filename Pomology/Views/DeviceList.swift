import SwiftData
import SwiftUI

struct DeviceList: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.modelContext) private var context
	@Environment(Browser.self) private var browser
	@Query private var saved: [SavedDevice]
	let devices: [Device]
	var selection: Binding<Route?>? = nil

	var body: some View {
		Group {
			if let selection {
				List(selection: selection) {
					rows(selectable: true)
				}
			} else {
				List {
					rows(selectable: false)
				}
			}
		}
		.scrollContentBackground(.hidden)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.listStyle(.inset)
	}

	@ViewBuilder private func rows(selectable: Bool) -> some View {
		let currentDeviceID = catalogue.currentDevice?.id
		ForEach(devices) { device in
			let isBookmarked = saved.isOn(\.isBookmarked, for: device)
			let isCurrent = device.id == currentDeviceID
			let route = Route.device(device.id)
			let row = DeviceRow(
				device: device,
				isBookmarked: isBookmarked,
				isOwned: saved.isOwned(device, currentDeviceID: currentDeviceID),
				isCurrentDevice: isCurrent
			)
			Group {
				if selectable {
					row
				} else {
					NavigationLink(value: route) { row }
				}
			}
			.swipeActions(edge: .trailing) {
				Button(isBookmarked ? "Remove Bookmark" : "Bookmark", systemImage: isBookmarked ? "bookmark.slash" : "bookmark") {
					saved.toggle(\.isBookmarked, for: device, in: context)
				}
				.tint(.orange)
			}
			.swipeActions(edge: .leading) {
				Button("Compare", systemImage: "square.split.2x1") { browser.toggleCompared(device) }
					.tint(.blue)
					.disabled(!browser.canCompareMore(for: device) && !browser.isCompared(device))
			}
			.contextMenu { DeviceActions(device: device) }
			.selectionTag(route, enabled: selectable)
		}
	}
}

extension View {
	@ViewBuilder func selectionTag(_ route: Route, enabled: Bool) -> some View {
		if enabled {
			tag(route)
		} else {
			self
		}
	}
}

struct DeviceRow: View {
	@Environment(\.catalogue) private var catalogue
	@AppStorage(Setting.showsAdvanced) private var showsAdvanced = false
	@AppStorage(Setting.units) private var units = UnitSystem.metric
	let device: Device
	var isBookmarked = false
	var isOwned = false
	var isCurrentDevice = false

	var body: some View {
		let formatter = SpecFormatter(units: units, catalogue: catalogue)
		HStack(spacing: 14) {
			DeviceArt(device: device)
				.frame(width: 34, height: 44)
			VStack(alignment: .leading, spacing: 3) {
				HStack(spacing: 6) {
					Text(device.name).font(.headline)
					if isOwned {
						Image(systemName: "checkmark.seal.fill")
							.font(.caption)
							.foregroundStyle(.tint)
							.accessibilityLabel("Owned")
					}
					if isBookmarked {
						Image(systemName: "bookmark.fill")
							.font(.caption)
							.foregroundStyle(.orange)
							.accessibilityLabel("Bookmarked")
					}
					if isCurrentDevice {
						Text("This Device")
							.font(.caption)
							.foregroundStyle(.secondary)
					}
				}
				HStack(spacing: 10) {
					if let year = device.year { Text(String(year)).monospaced() }
					formatter.text(catalogue.row("chip", for: device))
				}
				.font(.subheadline)
				.foregroundStyle(.secondary)
				if showsAdvanced {
					ViewThatFits(in: .horizontal) {
						HStack(spacing: 10) { details(formatter) }
						VStack(alignment: .leading, spacing: 2) { details(formatter) }
					}
					.font(.caption)
					.foregroundStyle(.secondary)
				}
			}
		}
		.padding(.vertical, 4)
	}

	@ViewBuilder private func details(_ formatter: SpecFormatter) -> some View {
		ForEach(["screen.0.screenSize", "ram", "weight", "videoPlayback"], id: \.self) { id in
			if let row = catalogue.row(id, for: device), row.isKnown {
				formatter.text(row)
					.accessibilityLabel("\(row.label): \(formatter.plain(row))")
			}
		}
	}
}

/// Stands in for the product photo until we have images we can ship.
struct DeviceArt: View {
	let device: Device

	var body: some View {
		Image(systemName: device.artSymbol)
			.resizable()
			.scaledToFit()
			.fontWeight(.ultraLight)
			.foregroundStyle(.secondary)
			.accessibilityHidden(true)
	}
}

/// The actions every device offers, for context menus.
struct DeviceActions: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.modelContext) private var context
	@Environment(\.openWindow) private var openWindow
	@Environment(\.supportsMultipleWindows) private var supportsMultipleWindows
	@Environment(Browser.self) private var browser
	@Query private var saved: [SavedDevice]
	let device: Device

	var body: some View {
		let currentDeviceID = catalogue.currentDevice?.id
		let isCurrent = device.id == currentDeviceID
		let isBookmarked = saved.isOn(\.isBookmarked, for: device)
		let isOwned = saved.isOwned(device, currentDeviceID: currentDeviceID)
		let isCompared = browser.isCompared(device)
		Button(isBookmarked ? "Remove Bookmark" : "Bookmark", systemImage: isBookmarked ? "bookmark.slash" : "bookmark") {
			saved.toggle(\.isBookmarked, for: device, in: context)
		}
		if isCurrent {
			Button("This Device", systemImage: "checkmark.seal.fill") {}
				.disabled(true)
		} else {
			Button(isOwned ? "I Don't Own This" : "I Own This", systemImage: "checkmark.seal") {
				saved.toggleOwned(for: device, currentDeviceID: currentDeviceID, in: context)
			}
		}
		Button(isCompared ? "Remove from Compare" : "Add to Compare", systemImage: "square.split.2x1") {
			browser.toggleCompared(device)
		}
		.disabled(!isCompared && !browser.canCompareMore(for: device))
		if supportsMultipleWindows {
			Button("Open in New Window", systemImage: "macwindow.badge.plus") {
				openWindow(id: "device", value: device.id)
			}
		}
	}
}
