import SwiftData
import SwiftUI

struct CollectionView: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.modelContext) private var context
	@Environment(Browser.self) private var browser
	@Query private var saved: [SavedDevice]
	var selection: Binding<Route?>?

	var body: some View {
		let currentDeviceID = catalogue.currentDevice?.id
		let owned = catalogue.devices.filter { saved.isOwned($0, currentDeviceID: currentDeviceID) }
		let bookmarked = catalogue.devices.filter { saved.isBookmarked($0) }
		Group {
			if owned.isEmpty, bookmarked.isEmpty {
				ContentUnavailableView(
					"Nothing in Your Collection",
					systemImage: "rectangle.stack",
					description: Text("Devices you own or bookmark show up here.")
				)
			} else {
				Group {
					if let selection {
						List(selection: selection) {
							sections(owned: owned, bookmarked: bookmarked, currentDeviceID: currentDeviceID, selectable: true)
						}
					} else {
						List {
							sections(owned: owned, bookmarked: bookmarked, currentDeviceID: currentDeviceID, selectable: false)
						}
					}
				}
				.scrollContentBackground(.hidden)
				.scrollEdgeEffectStyle(.soft, for: .all)
				.contentMargins(.top, 0, for: .scrollContent)
				.listStyle(.inset)
			}
		}
		.toolbarTitleDisplayMode(.inline)
		.refreshable {
			await CloudSync.nudge(context: context)
		}
	}

	@ViewBuilder private func sections(owned: [Device], bookmarked: [Device], currentDeviceID: String?, selectable: Bool) -> some View {
		if !owned.isEmpty {
			Section("Devices I Own") {
				ForEach(owned) { device in
					row(
						device: device,
						isBookmarked: saved.isBookmarked(device),
						isCurrentDevice: device.id == currentDeviceID,
						selectable: selectable,
						trailingTitle: device.id == currentDeviceID ? nil : "I Don't Own This",
						trailingSymbol: "checkmark.seal",
						trailingTint: .red
					) {
						saved.toggleOwned(for: device, currentDeviceID: currentDeviceID, in: context)
					}
				}
			}
		}
		if !bookmarked.isEmpty {
			Section("Bookmarks") {
				ForEach(bookmarked) { device in
					row(
						device: device,
						isOwned: saved.isOwned(device, currentDeviceID: currentDeviceID),
						isCurrentDevice: device.id == currentDeviceID,
						selectable: selectable,
						trailingTitle: "Remove Bookmark",
						trailingSymbol: "bookmark.slash",
						trailingTint: .orange
					) {
						saved.toggleBookmark(for: device, in: context)
					}
				}
			}
		}
	}

	private func row(
		device: Device,
		isBookmarked: Bool = false,
		isOwned: Bool = false,
		isCurrentDevice: Bool = false,
		selectable: Bool,
		trailingTitle: String?,
		trailingSymbol: String,
		trailingTint: Color,
		onTrailing: @escaping () -> Void
	) -> some View {
		let rowContent = DeviceRow(device: device, isBookmarked: isBookmarked, isOwned: isOwned, isCurrentDevice: isCurrentDevice)
		return Group {
			if selectable {
				rowContent
			} else {
				NavigationLink(value: Route.device(device.id)) { rowContent }
			}
		}
		.swipeActions(edge: .trailing) {
			if let trailingTitle {
				Button(trailingTitle, systemImage: trailingSymbol, action: onTrailing)
					.tint(trailingTint)
			}
		}
		.swipeActions(edge: .leading) {
			let isCompared = browser.isCompared(device)
			Button("Compare", systemImage: "square.split.2x1") { browser.toggleCompared(device) }
				.tint(.blue)
				.disabled(!browser.canCompareMore(for: device) && !isCompared)
		}
		.contextMenu { DeviceActions(device: device) }
		.selectionTag(.device(device.id), enabled: selectable)
	}
}
