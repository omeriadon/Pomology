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
		let bookmarked = catalogue.groups.filter { saved.isBookmarked($0) }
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

	@ViewBuilder private func sections(owned: [Device], bookmarked: [DeviceGroup], currentDeviceID: String?, selectable: Bool) -> some View {
		if !owned.isEmpty {
			Section("Devices I Own") {
				ForEach(owned) { device in
					let isCurrent = device.id == currentDeviceID
					let single = DeviceGroup(id: device.id, name: device.name, variants: [device])
					let parentGroup = catalogue.group(device.id) ?? single
					row(
						rowGroup: single,
						actionGroup: parentGroup,
						focusedDevice: device,
						compareDevice: device,
						linkDevice: device,
						tagRoute: Route.device(device.id),
						isBookmarked: saved.isBookmarked(parentGroup),
						isCurrentDevice: isCurrent,
						selectable: selectable,
						trailingTitle: isCurrent ? nil : "I Don't Own This",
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
				ForEach(bookmarked) { group in
					let preferred = saved.preferredVariant(in: group, currentDeviceID: currentDeviceID)
					row(
						rowGroup: group,
						actionGroup: group,
						focusedDevice: nil,
						compareDevice: preferred,
						linkDevice: preferred,
						tagRoute: Route.device(group.primary.id),
						isOwned: saved.isAnyOwned(in: group, currentDeviceID: currentDeviceID),
						isCurrentDevice: group.variants.contains { $0.id == currentDeviceID },
						selectable: selectable,
						trailingTitle: "Remove Bookmark",
						trailingSymbol: "bookmark.slash",
						trailingTint: .orange
					) {
						saved.toggleBookmark(for: group, in: context)
					}
				}
			}
		}
	}

	private func row(
		rowGroup: DeviceGroup,
		actionGroup: DeviceGroup,
		focusedDevice: Device?,
		compareDevice: Device,
		linkDevice: Device,
		tagRoute: Route,
		isBookmarked: Bool = false,
		isOwned: Bool = false,
		isCurrentDevice: Bool = false,
		selectable: Bool,
		trailingTitle: String?,
		trailingSymbol: String,
		trailingTint: Color,
		onTrailing: @escaping () -> Void
	) -> some View {
		let rowContent = DeviceRow(group: rowGroup, isBookmarked: isBookmarked, isOwned: isOwned, isCurrentDevice: isCurrentDevice)
		return Group {
			if selectable {
				rowContent
			} else {
				NavigationLink(value: Route.device(linkDevice.id)) { rowContent }
			}
		}
		.swipeActions(edge: .trailing) {
			if let trailingTitle {
				Button(trailingTitle, systemImage: trailingSymbol, action: onTrailing)
					.tint(trailingTint)
			}
		}
		.swipeActions(edge: .leading) {
			let isCompared = browser.isCompared(compareDevice)
			Button("Compare", systemImage: "square.split.2x1") { browser.toggleCompared(compareDevice) }
				.tint(.blue)
				.disabled(!browser.canCompareMore(for: compareDevice) && !isCompared)
		}
		.contextMenu { DeviceActions(group: actionGroup, focusedDevice: focusedDevice) }
		.selectionTag(tagRoute, enabled: selectable)
	}
}
