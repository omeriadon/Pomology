import SwiftData
import SwiftUI

struct DeviceList: View {
	@Environment(\.modelContext) private var context
	@Environment(Browser.self) private var browser
	@Query private var saved: [SavedDevice]
	let devices: [Device]

	var body: some View {
		List(devices) { device in
			NavigationLink(value: Route.device(device.id)) {
				DeviceRow(device: device, isBookmarked: saved.isOn(\.isBookmarked, for: device))
			}
			.swipeActions(edge: .trailing) {
				Button("Bookmark", systemImage: "bookmark") {
					saved.toggle(\.isBookmarked, for: device, in: context)
				}
				.tint(.orange)
			}
			.swipeActions(edge: .leading) {
				Button("Compare", systemImage: "square.split.2x1") { browser.toggleCompared(device) }
					.tint(.blue)
					.disabled(!browser.canCompareMore && !browser.isCompared(device))
			}
			.contextMenu { DeviceActions(device: device) }
		}
		.scrollContentBackground(.hidden)
		.listStyle(.inset)
	}
}

struct DeviceRow: View {
	@Environment(\.catalogue) private var catalogue
	@AppStorage(Setting.showsAdvanced) private var showsAdvanced = false
	@AppStorage(Setting.units) private var units = UnitSystem.metric
	let device: Device
	var isBookmarked = false

	var body: some View {
		let formatter = SpecFormatter(units: units, catalogue: catalogue)
		HStack(spacing: 14) {
			DeviceArt(device: device)
				.frame(width: 34, height: 44)
			VStack(alignment: .leading, spacing: 3) {
				HStack(spacing: 6) {
					Text(device.name).font(.headline)
					if isBookmarked {
						Image(systemName: "bookmark.fill")
							.font(.caption)
							.foregroundStyle(.orange)
							.accessibilityLabel("Bookmarked")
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
		Image(systemName: symbol)
			.resizable()
			.scaledToFit()
			.fontWeight(.ultraLight)
			.foregroundStyle(.secondary)
			.accessibilityHidden(true)
	}

	private var symbol: String {
		guard device.category == "iphone" else { return device.symbol }
		let housing = device.screens.first?.specs["cutout"]?.value.strings ?? []
		return if housing.contains("Home Button Bezel") {
			"iphone.gen1"
		} else if housing.contains("Notch") {
			"iphone.gen2"
		} else {
			"iphone.gen3"
		}
	}
}

/// The actions every device offers, for context menus.
struct DeviceActions: View {
	@Environment(\.modelContext) private var context
	@Environment(\.openWindow) private var openWindow
	@Environment(\.supportsMultipleWindows) private var supportsMultipleWindows
	@Environment(Browser.self) private var browser
	@Query private var saved: [SavedDevice]
	let device: Device

	var body: some View {
		let isBookmarked = saved.isOn(\.isBookmarked, for: device)
		let isOwned = saved.isOn(\.isOwned, for: device)
		let isCompared = browser.isCompared(device)
		Button(isBookmarked ? "Remove Bookmark" : "Bookmark", systemImage: isBookmarked ? "bookmark.slash" : "bookmark") {
			saved.toggle(\.isBookmarked, for: device, in: context)
		}
		Button(isOwned ? "I Don't Own This" : "I Own This", systemImage: "checkmark.seal") {
			saved.toggle(\.isOwned, for: device, in: context)
		}
		Button(isCompared ? "Remove from Compare" : "Add to Compare", systemImage: "square.split.2x1") {
			browser.toggleCompared(device)
		}
		.disabled(!isCompared && !browser.canCompareMore)
		if supportsMultipleWindows {
			Button("Open in New Window", systemImage: "macwindow.badge.plus") {
				openWindow(id: "device", value: device.id)
			}
		}
	}
}
