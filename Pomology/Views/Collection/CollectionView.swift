import SwiftData
import SwiftUI

struct CollectionView: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(\.catalogue) private var catalogue
	@Environment(\.modelContext) private var context
	@Environment(Browser.self) private var browser
	@Query private var saved: [SavedDevice]
	var selection: Binding<Route?>?

	var body: some View {
		let section = browser.collectionSection
		ZStack {
			content(for: section)
				.id(section)
				.transition(.blurOpacity)
		}
		.animation(reduceMotion ? nil : .smooth(duration: 0.28), value: section)
		.toolbar {
			ToolbarItem(placement: .navigation) {
				CollectionSectionMenu()
			}
		}
		.toolbarTitleDisplayMode(.inline)
		.fontDesign(.monospaced)
		.haptic(.selection, trigger: section)
		.refreshable {
			await CloudSync.nudge(context: context)
		}
	}

	@ViewBuilder private func content(for section: CollectionSection) -> some View {
		let currentDeviceID = catalogue.currentDevice?.id
		let owned = section == .owned ? catalogue.devices.filter { saved.isOwned($0, currentDeviceID: currentDeviceID) } : []
		let bookmarked = section == .bookmarks ? catalogue.groups.filter { saved.isBookmarked($0) } : []
		if owned.isEmpty, bookmarked.isEmpty {
			ContentUnavailableView(
				section == .owned ? "No Devices Yet" : "No Bookmarks",
				systemImage: section.symbol,
				description: Text(section == .owned ? "Devices you own show up here." : "Devices you bookmark show up here.")
			)
		} else {
			Group {
				if let selection {
					List(selection: selection) {
						rows(owned: owned, bookmarked: bookmarked, currentDeviceID: currentDeviceID, selectable: true)
					}
				} else {
					List {
						rows(owned: owned, bookmarked: bookmarked, currentDeviceID: currentDeviceID, selectable: false)
					}
				}
			}
			.scrollContentBackground(.hidden)
			.scrollEdgeEffectStyle(.soft, for: .all)
			.contentMargins(.top, 0, for: .scrollContent)
			.listStyle(.inset)
			.keepsScrollPosition("root.collection.\(section.rawValue)")
		}
	}

	@ViewBuilder private func rows(owned: [Device], bookmarked: [DeviceGroup], currentDeviceID: String?, selectable: Bool) -> some View {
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

/// Switches the Collection screen between its lists.
private struct CollectionSectionMenu: View {
	@Environment(Browser.self) private var browser

	var body: some View {
		@Bindable var browser = browser
		Menu {
			Picker("List", selection: $browser.collectionSection) {
				ForEach(CollectionSection.allCases) { section in
					Label(section.title, systemImage: section.symbol).tag(section)
				}
			}
		} label: {
			// Every name takes up room, unseen, so the menu keeps one width. A menu that changes width as it closes glitches.
			ZStack {
				ForEach(CollectionSection.allCases) { section in
					name(of: section).hidden()
				}
				name(of: browser.collectionSection)
			}
			.fixedSize()
		}
	}

	/// Not a Label: the toolbar would drop the name.
	private func name(of section: CollectionSection) -> some View {
		HStack(spacing: 6) {
			Image(systemName: section.symbol)
			Text(section.title)
				.font(.headline)
		}
	}
}
