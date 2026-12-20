import SwiftData
import SwiftUI

struct CollectionView: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(\.catalogue) private var catalogue
	@Environment(\.modelContext) private var context
	@Environment(Browser.self) private var browser
	@Environment(SavedLibrary.self) private var saved
	var selection: Binding<Route?>?
	@State private var shownBand: Band?

	var body: some View {
		let section = browser.collectionSection
		ZStack {
			content(for: section)
				.id(section)
				.transition(.blurOpacity)
		}
		// Only where the menu swaps the list. A wide window's sidebar changes columns at once.
		.animation(reduceMotion || selection != nil ? nil : .smooth(duration: 0.28), value: section)
		.toolbar {
			// In a wide window the sidebar lists each one.
			if selection == nil {
				#if os(iOS)
					ToolbarItem(placement: .topBarLeading) {
						CollectionSectionMenu()
					}
				#else
					ToolbarItem(placement: .navigation) {
						CollectionSectionMenu()
					}
				#endif
			}
		}
		.sheet(item: $shownBand) { BandDetail(band: $0).hidesTabBar() }
		.toolbarTitleDisplayMode(.inline)
		.fontDesign(.monospaced)
		.haptic(.selection, trigger: section)
		.refreshable {
			await CloudSync.nudge(context: context)
		}
	}

	@ViewBuilder private func content(for section: CollectionSection) -> some View {
		let currentDeviceID = catalogue.currentDevice?.id
		let devices = saved.devices(in: section, of: catalogue)
		let parts = saved.accessories(in: section, of: catalogue)
		let bands = saved.bands(in: section, of: catalogue)
		if devices.isEmpty, parts.isEmpty, bands.isEmpty {
			ContentUnavailableView(
				section == .owned ? "No Devices Yet" : "No Bookmarks",
				systemImage: section.symbol,
				description: Text(section == .owned ? "Devices and accessories you own show up here." : "Devices and accessories you bookmark show up here.")
			)
		} else {
			Group {
				if let selection {
					PromptList(selection: selection) {
						rows(devices: devices, section: section, currentDeviceID: currentDeviceID, selectable: true)
						accessoryRows(parts, section: section, selectable: true)
						bandRows(bands, section: section)
					}
				} else {
					List {
						rows(devices: devices, section: section, currentDeviceID: currentDeviceID, selectable: false)
						accessoryRows(parts, section: section, selectable: false)
						bandRows(bands, section: section)
					}
				}
			}
			.scrollContentBackground(.hidden)
			.scrollEdgeEffectStyle(.soft, for: .all)
			.contentMargins(.top, 0, for: .scrollContent)
			.listStyle(.inset)
			.headersScroll()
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
					case .owned: saved.disown(device)
					case .bookmarks: saved.toggleBookmark(for: device)
				}
			}
		}
	}

	@ViewBuilder private func accessoryRows(_ parts: [Part], section: CollectionSection, selectable: Bool) -> some View {
		if !parts.isEmpty {
			Section("Accessories") {
				PartRows(parts: parts, selectable: selectable, section: section)
			}
		}
	}

	/// Each band on its own. They open the same sheet as on their family's page.
	@ViewBuilder private func bandRows(_ bands: [Band], section: CollectionSection) -> some View {
		if !bands.isEmpty {
			let isOwned = section == .owned
			Section("Watch Bands") {
				ForEach(bands) { band in
					Button {
						shownBand = band
					} label: {
						CatalogueRow(
							title: band.name,
							detail: band.part.name,
							isOwned: !isOwned && saved.isOwned(band),
							isBookmarked: isOwned && saved.isBookmarked(band)
						) { _ in
							BandPhoto(asset: band.image)
						}
					}
					.buttonStyle(.plain)
					.swipeActions(edge: .trailing) {
						switch section {
							case .owned:
								Button("I Don't Own This", systemImage: "checkmark.seal") { saved.toggleOwned(band) }
									.tint(.red)
							case .bookmarks:
								Button("Remove Bookmark", systemImage: "bookmark.slash") { saved.toggleBookmark(for: band) }
									.tint(.orange)
						}
					}
					.contextMenu { BandActions(band: band) }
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
		.listRowInsets(.catalogueRow)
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
		.pickable(Route.device(device.id), enabled: selectable)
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
