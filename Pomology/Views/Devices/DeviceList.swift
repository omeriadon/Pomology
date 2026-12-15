import SwiftData
import SwiftUI

struct DeviceList: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.modelContext) private var context
	@Environment(Browser.self) private var browser
	@Query private var saved: [SavedDevice]
	let devices: [Device]
	var selection: Binding<Route?>?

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
		.keepsScrollPosition("root.devices.\(browser.category.rawValue)")
	}

	/// The devices grouped by year of release, in the order they're sorted.
	private var yearSections: [YearSection] {
		var sections: [YearSection] = []
		for device in devices {
			if let index = sections.firstIndex(where: { $0.year == device.year }) {
				sections[index].devices.append(device)
			} else {
				sections.append(YearSection(year: device.year, devices: [device]))
			}
		}
		return sections
	}

	@ViewBuilder private func rows(selectable: Bool) -> some View {
		let currentDeviceID = catalogue.currentDevice?.id
		ForEach(yearSections) { section in
			Section {
				ForEach(section.devices) { device in
					listRow(device, selectable: selectable, currentDeviceID: currentDeviceID)
				}
			} header: {
				Text(section.title)
			}
		}
	}

	@ViewBuilder private func listRow(_ device: Device, selectable: Bool, currentDeviceID: String?) -> some View {
		let isBookmarked = saved.isBookmarked(device)
		let isOwned = saved.isOwned(device, currentDeviceID: currentDeviceID)
		let isCurrent = device.id == currentDeviceID
		let route = Route.device(device.id)
		let row = DeviceRow(
			device: device,
			isBookmarked: isBookmarked,
			isOwned: isOwned,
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
				saved.toggleBookmark(for: device, in: context)
			}
			.tint(.orange)
		}
		.swipeActions(edge: .leading) {
			let isCompared = browser.isCompared(device)
			Button("Compare", systemImage: "square.split.2x1") { browser.toggleCompared(device) }
				.tint(.blue)
				.disabled(!browser.canCompareMore(for: device) && !isCompared)
		}
		.contextMenu { DeviceActions(device: device) }
		.selectionTag(route, enabled: selectable)
	}
}

/// The devices released in one year, shown under that year's heading.
private struct YearSection: Identifiable {
	let year: Int?
	var devices: [Device]

	var id: Int? { year }
	var title: String { year.map { String($0) } ?? "Unknown Year" }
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
	let device: Device
	var isBookmarked = false
	var isOwned = false
	var isCurrentDevice = false

	var body: some View {
		let chipName = device.chipID.flatMap { catalogue.parts[$0]?.name }
		HStack(spacing: 14) {
			DeviceArt(device: device)
				.frame(width: 64, height: 54)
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
				if let chipName {
					Text(chipName)
						.font(.subheadline)
						.foregroundStyle(.secondary)
				}
			}
		}
		.padding(.vertical, 4)
	}
}

/// The product image, or a symbol that stands in until there's one.
struct DeviceArt: View {
	let device: Device

	var body: some View {
		Group {
			if let asset = device.imageAsset {
				Image(asset)
					.resizable()
					.scaledToFit()
			} else {
				RemoteImage(url: device.imageURL) { symbol }
			}
		}
		.accessibilityHidden(true)
	}

	private var symbol: some View {
		Image(systemName: device.artSymbol)
			.resizable()
			.scaledToFit()
			.foregroundStyle(.secondary)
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
		let isBookmarked = saved.isBookmarked(device)
		Button(isBookmarked ? "Remove Bookmark" : "Bookmark", systemImage: isBookmarked ? "bookmark.slash" : "bookmark") {
			saved.toggleBookmark(for: device, in: context)
		}
		ownButton(currentDeviceID: currentDeviceID)
		compareButton()
		if supportsMultipleWindows {
			Button("Open in New Window", systemImage: "macwindow.badge.plus") {
				openWindow(id: "device", value: device.id)
			}
		}
	}

	@ViewBuilder private func ownButton(currentDeviceID: String?) -> some View {
		let isCurrent = device.id == currentDeviceID
		let isOwned = saved.isOwned(device, currentDeviceID: currentDeviceID)
		if isCurrent {
			Button("This Device", systemImage: "checkmark.seal.fill") {}
				.disabled(true)
		} else {
			let title = isOwned ? "I Don't Own This" : "I Own This"
			let symbol = isOwned ? "checkmark.seal.fill" : "checkmark.seal"
			Button(title, systemImage: symbol) {
				saved.toggleOwned(for: device, currentDeviceID: currentDeviceID, in: context)
			}
		}
	}

	@ViewBuilder private func compareButton() -> some View {
		let isCompared = browser.isCompared(device)
		let title = isCompared ? "Remove from Compare" : "Add to Compare"
		Button(title, systemImage: "square.split.2x1") {
			browser.toggleCompared(device)
		}
		.disabled(!isCompared && !browser.canCompareMore(for: device))
	}
}
