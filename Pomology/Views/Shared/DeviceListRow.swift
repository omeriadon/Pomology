import SwiftUI

/// One row in a device list: a single device, or several variants combined under their shared name.
struct DeviceEntry: Identifiable {
	var variants: [Device]
	private(set) var primary: Device

	init(variants: [Device]) {
		self.variants = variants
		primary = variants[0]
	}

	var id: String { isCombined ? "group.\(primary.variantGroup?.id ?? primary.id)" : primary.id }
	var isCombined: Bool { variants.count > 1 }
	var title: String { isCombined ? (primary.variantGroup?.name ?? primary.name) : primary.name }

	/// Turns devices into rows, in the order given. With `combine`, variants of one device share a row.
	static func rows(for devices: [Device], combine: Bool, currentDeviceID: String?) -> [DeviceEntry] {
		var entries: [DeviceEntry] = []
		var rowIndexByGroup: [String: Int] = [:]

		for device in devices {
			if combine, let groupID = device.variantGroup?.id {
				if let index = rowIndexByGroup[groupID] {
					entries[index].variants.append(device)
					continue
				}
				rowIndexByGroup[groupID] = entries.count
			}
			entries.append(DeviceEntry(variants: [device]))
		}

		if combine {
			for index in entries.indices {
				entries[index].normalise(currentDeviceID: currentDeviceID)
			}
		}
		return entries
	}

	private mutating func normalise(currentDeviceID: String?) {
		guard variants.count > 1 else { return }
		variants.sort {
			($0.variantGroup?.label ?? $0.name).localizedStandardCompare($1.variantGroup?.label ?? $1.name) == .orderedAscending
		}
		primary = variants.first { $0.id == currentDeviceID } ?? variants[0]
	}
}

/// The one device row every list uses, on the OS pages and in the Devices list alike.
/// It has the standard artwork and title, saved marks, a link to the device, swipe actions and a context menu.
struct DeviceListRow: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(SavedLibrary.self) private var saved
	let entry: DeviceEntry
	/// Set where the row picks a device in a sidebar. Otherwise the row links to the device's page.
	var selectable = false
	var showsChevron = false

	var body: some View {
		let device = entry.primary
		let currentDeviceID = catalogue.currentDevice?.id
		let isBookmarked = entry.variants.contains { saved.isBookmarked($0) }
		let isOwned = entry.variants.contains { saved.isOwned($0, currentDeviceID: currentDeviceID) }
		let isCurrent = entry.variants.contains { $0.id == currentDeviceID }
		let route = Route.device(device.id)
		let row = CatalogueRow(
			title: entry.title,
			detail: isCurrent ? "This Device" : (entry.isCombined ? "\(entry.variants.count) variants" : nil),
			isOwned: isOwned,
			isBookmarked: isBookmarked,
			showsChevron: showsChevron
		) { _ in
			DeviceArt(device: device)
		}
		Group {
			if selectable {
				row
			} else {
				RouteLink(route: route) { row }
			}
		}
		.modifier(DeviceRowActions(entry: entry))
		.pickable(route, enabled: selectable)
	}
}

/// The swipes and context menu every device row offers.
struct DeviceRowActions: ViewModifier {
	@Environment(Browser.self) private var browser
	@Environment(SavedLibrary.self) private var saved
	let entry: DeviceEntry

	func body(content: Content) -> some View {
		let device = entry.primary
		let isBookmarked = entry.variants.contains { saved.isBookmarked($0) }
		content
			.swipeActions(edge: .trailing) {
				Button(isBookmarked ? "Remove Bookmark" : "Bookmark", systemImage: isBookmarked ? "bookmark.slash" : "bookmark") {
					saved.toggleBookmark(for: device)
				}
				.tint(.orange)
			}
			.swipeActions(edge: .leading) {
				let isCompared = browser.isCompared(device)
				Button("Compare", systemImage: "square.split.2x1") { browser.toggleCompared(device) }
					.tint(.blue)
					.disabled(!browser.canCompareMore(for: device) && !isCompared)
			}
			.contextMenu { DeviceActions(device: device, variants: entry.isCombined ? entry.variants : []) }
	}
}
