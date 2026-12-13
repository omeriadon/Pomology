import SwiftData
import SwiftUI

struct CollectionView: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.modelContext) private var context
	@Environment(Browser.self) private var browser
	@Query private var saved: [SavedDevice]

	var body: some View {
		let currentDeviceID = catalogue.currentDevice?.id
		let owned = catalogue.devices.filter { saved.isOwned($0, currentDeviceID: currentDeviceID) }
		let bookmarked = catalogue.devices.filter { saved.isOn(\.isBookmarked, for: $0) }
		Group {
			if owned.isEmpty && bookmarked.isEmpty {
				ContentUnavailableView(
					"Nothing in Your Collection",
					systemImage: "rectangle.stack",
					description: Text("Devices you own or bookmark show up here.")
				)
			} else {
				List {
					if !owned.isEmpty {
						Section("Devices I Own") {
							ForEach(owned) { device in
								let isCurrent = device.id == currentDeviceID
								row(
									device,
									isBookmarked: saved.isOn(\.isBookmarked, for: device),
									isCurrentDevice: isCurrent,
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
							ForEach(bookmarked) { device in
								row(
									device,
									isOwned: saved.isOwned(device, currentDeviceID: currentDeviceID),
									isCurrentDevice: device.id == currentDeviceID,
									trailingTitle: "Remove Bookmark",
									trailingSymbol: "bookmark.slash",
									trailingTint: .orange
								) {
									saved.toggle(\.isBookmarked, for: device, in: context)
								}
							}
						}
					}
				}
				.scrollContentBackground(.hidden)
				.scrollEdgeEffectStyle(.soft, for: .all)
				.listStyle(.inset)
			}
		}
		.navigationTitle("Collection")
		.toolbarTitleDisplayMode(.inline)
	}

	private func row(
		_ device: Device,
		isBookmarked: Bool = false,
		isOwned: Bool = false,
		isCurrentDevice: Bool = false,
		trailingTitle: String?,
		trailingSymbol: String,
		trailingTint: Color,
		onTrailing: @escaping () -> Void
	) -> some View {
		NavigationLink(value: Route.device(device.id)) {
			DeviceRow(device: device, isBookmarked: isBookmarked, isOwned: isOwned, isCurrentDevice: isCurrentDevice)
		}
		.swipeActions(edge: .trailing) {
			if let trailingTitle {
				Button(trailingTitle, systemImage: trailingSymbol, action: onTrailing)
					.tint(trailingTint)
			}
		}
		.swipeActions(edge: .leading) {
			Button("Compare", systemImage: "square.split.2x1") { browser.toggleCompared(device) }
				.tint(.blue)
				.disabled(!browser.canCompareMore(for: device) && !browser.isCompared(device))
		}
		.contextMenu { DeviceActions(device: device) }
	}
}
