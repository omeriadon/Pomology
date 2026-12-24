import SwiftData
import SwiftUI

struct CollectionView: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(\.modelContext) private var context
	@Environment(Browser.self) private var browser
	var selection: Binding<Route?>?

	/// Only where the menu swaps the list. A wide window's sidebar changes columns at once.
	private var sectionAnimation: Animation? {
		reduceMotion || selection != nil ? nil : .smooth(duration: 0.28)
	}

	var body: some View {
		let section = browser.collectionSection
		ZStack {
			CollectionSectionContent(section: section, selection: selection)
				.id(section)
				.transition(.blurOpacity)
		}
		.animation(sectionAnimation, value: section)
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
		.toolbarTitleDisplayMode(.inline)
		.fontDesign(.monospaced)
		.haptic(.selection, trigger: section)
		.refreshable {
			await CloudSync.nudge(context: context)
		}
	}
}

private struct CollectionSectionContent: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(SavedLibrary.self) private var saved
	let section: CollectionSection
	let selection: Binding<Route?>?

	private var emptyTitle: String {
		section == .owned ? "No Devices Yet" : "No Bookmarks"
	}

	private var emptyDescription: String {
		section == .owned
			? "Devices and accessories you own show up here."
			: "Devices and accessories you bookmark show up here."
	}

	var body: some View {
		let currentDeviceID = catalogue.currentDevice?.id
		let devices = saved.devices(in: section, of: catalogue)
		let parts = saved.accessories(in: section, of: catalogue)
		let bands = saved.bands(in: section, of: catalogue)

		if devices.isEmpty, parts.isEmpty, bands.isEmpty {
			ContentUnavailableView(emptyTitle, systemImage: section.symbol, description: Text(emptyDescription))
		} else {
			Group {
				if let selection {
					PromptList(selection: selection) {
						CollectionDeviceRows(devices: devices, section: section, currentDeviceID: currentDeviceID, selectable: true)
						CollectionAccessorySection(parts: parts, section: section, selectable: true)
						CollectionBandSection(bands: bands, section: section, selectable: true)
					}
				} else {
					List {
						CollectionDeviceRows(devices: devices, section: section, currentDeviceID: currentDeviceID, selectable: false)
						CollectionAccessorySection(parts: parts, section: section, selectable: false)
						CollectionBandSection(bands: bands, section: section, selectable: false)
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
}

private struct CollectionDeviceRows: View {
	let devices: [Device]
	let section: CollectionSection
	let currentDeviceID: String?
	let selectable: Bool

	var body: some View {
		ForEach(devices) { device in
			CollectionDeviceRow(
				device: device,
				section: section,
				currentDeviceID: currentDeviceID,
				selectable: selectable
			)
		}
	}
}

private struct CollectionDeviceRow: View {
	@Environment(Browser.self) private var browser
	@Environment(SavedLibrary.self) private var saved
	let device: Device
	let section: CollectionSection
	let currentDeviceID: String?
	let selectable: Bool

	private var isOwnedSection: Bool { section == .owned }
	private var isCurrent: Bool { device.id == currentDeviceID }
	private var trailingTitle: String? {
		isOwnedSection ? (isCurrent ? nil : "I Don't Own This") : "Remove Bookmark"
	}

	private var trailingSymbol: String {
		isOwnedSection ? "checkmark.seal" : "bookmark.fill"
	}

	private var trailingTint: Color {
		isOwnedSection ? .red : .orange
	}

	var body: some View {
		let rowContent = DeviceRow(
			device: device,
			isBookmarked: isOwnedSection && saved.isBookmarked(device),
			isOwned: !isOwnedSection && saved.isOwned(device, currentDeviceID: currentDeviceID),
			isCurrentDevice: isCurrent
		)
		let isCompared = browser.isCompared(device)

		Group {
			if selectable {
				rowContent
			} else {
				NavigationLink(value: Route.device(device.id)) { rowContent }
			}
		}
		.listRowInsets(.catalogueRow)
		.swipeActions(edge: .trailing) {
			if let trailingTitle {
				Button(trailingTitle, systemImage: trailingSymbol) {
					performTrailingAction()
				}
				.tint(trailingTint)
			}
		}
		.swipeActions(edge: .leading) {
			Button("Compare", systemImage: "square.split.2x1") { browser.toggleCompared(device) }
				.tint(.blue)
				.disabled(!browser.canCompareMore(for: device) && !isCompared)
		}
		.contextMenu { DeviceActions(device: device) }
		.pickable(Route.device(device.id), enabled: selectable)
	}

	private func performTrailingAction() {
		switch section {
			case .owned: saved.disown(device)
			case .bookmarks: saved.toggleBookmark(for: device)
		}
	}
}

private struct CollectionAccessorySection: View {
	let parts: [Part]
	let section: CollectionSection
	let selectable: Bool

	var body: some View {
		let accessories = parts.filter { $0.type != .legacy }
		let legacy = parts.filter { $0.type == .legacy }
		if !accessories.isEmpty {
			Section("Accessories") {
				PartRows(parts: accessories, selectable: selectable, section: section)
			}
		}
		if !legacy.isEmpty {
			Section("Legacy") {
				PartRows(parts: legacy, selectable: selectable, section: section)
			}
		}
	}
}

/// Each band on its own. They open the same page as from their family's.
private struct CollectionBandSection: View {
	let bands: [Band]
	let section: CollectionSection
	let selectable: Bool

	var body: some View {
		if !bands.isEmpty {
			Section("Watch Bands") {
				ForEach(bands) { band in
					CollectionBandRow(band: band, section: section, selectable: selectable)
				}
			}
		}
	}
}

private struct CollectionBandRow: View {
	@Environment(SavedLibrary.self) private var saved
	let band: Band
	let section: CollectionSection
	let selectable: Bool

	private var isOwnedSection: Bool { section == .owned }

	var body: some View {
		let row = CatalogueRow(
			title: band.name,
			detail: band.part.name,
			isOwned: !isOwnedSection && saved.isOwned(band),
			isBookmarked: isOwnedSection && saved.isBookmarked(band)
		) { _ in
			BandPhoto(asset: band.image, colour: band.colour)
		}
		Group {
			if selectable {
				row
			} else {
				NavigationLink(value: band.route) { row }
			}
		}
		.listRowInsets(.catalogueRow)
		.swipeActions(edge: .trailing) {
			if isOwnedSection {
				Button("I Don't Own This", systemImage: "checkmark.seal") { saved.toggleOwned(band) }
					.tint(.red)
			} else {
				Button("Remove Bookmark", systemImage: "bookmark.fill") { saved.toggleBookmark(for: band) }
					.tint(.orange)
			}
		}
		.contextMenu { BandActions(band: band) }
		.pickable(band.route, enabled: selectable)
	}
}
