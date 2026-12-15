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
		let devices = switch section {
			case .owned: catalogue.devices.filter { saved.isOwned($0, currentDeviceID: currentDeviceID) }
			case .bookmarks: catalogue.devices.filter { saved.isBookmarked($0) }
		}
		if devices.isEmpty {
			ContentUnavailableView(
				section == .owned ? "No Devices Yet" : "No Bookmarks",
				systemImage: section.symbol,
				description: Text(section == .owned ? "Devices you own show up here." : "Devices you bookmark show up here.")
			)
		} else {
			Group {
				if let selection {
					List(selection: selection) {
						rows(devices: devices, section: section, currentDeviceID: currentDeviceID, selectable: true)
					}
				} else {
					List {
						rows(devices: devices, section: section, currentDeviceID: currentDeviceID, selectable: false)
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

	@ViewBuilder private func rows(devices: [Device], section: CollectionSection, currentDeviceID: String?, selectable: Bool) -> some View {
		let isOwned = section == .owned
		ForEach(devices) { device in
			let isCurrent = device.id == currentDeviceID
			row(
				device: device,
				isBookmarked: isOwned && saved.isBookmarked(device),
				isOwned: !isOwned && saved.isOwned(device, currentDeviceID: currentDeviceID),
				isCurrentDevice: isCurrent,
				selectable: selectable,
				trailingTitle: isOwned ? (isCurrent ? nil : "I Don't Own This") : "Remove Bookmark",
				trailingSymbol: isOwned ? "checkmark.seal" : "bookmark.slash",
				trailingTint: isOwned ? .red : .orange
			) {
				switch section {
					case .owned: saved.toggleOwned(for: device, currentDeviceID: currentDeviceID, in: context)
					case .bookmarks: saved.toggleBookmark(for: device, in: context)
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
