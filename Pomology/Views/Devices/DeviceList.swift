import Defaults
import PomologyAssets
import SwiftUI

struct DeviceList: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Environment(SavedLibrary.self) private var saved
	@Default(.combineVariants) private var combineVariants
	let devices: [Device]
	var selection: Binding<Route?>?

	var body: some View {
		Group {
			if let selection {
				PromptList(selection: selection) {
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
		.headersScroll()
	}

	/// The devices grouped by year of release, in the order they're sorted.
	private var yearSections: [YearSection] {
		let currentDeviceID = catalogue.currentDevice?.id
		var sections: [YearSection] = []
		var seenGroups: [String: (section: Int, entry: Int)] = [:]

		for device in devices {
			let sectionIndex: Int
			if let existing = sections.firstIndex(where: { $0.year == device.year }) {
				sectionIndex = existing
			} else {
				sections.append(YearSection(year: device.year, entries: []))
				sectionIndex = sections.count - 1
			}

			if combineVariants, let groupID = device.variantGroup?.id {
				let key = "\(device.year ?? -1)/\(groupID)"
				if let place = seenGroups[key] {
					sections[place.section].entries[place.entry].variants.append(device)
					continue
				}
				seenGroups[key] = (sectionIndex, sections[sectionIndex].entries.count)
			}

			sections[sectionIndex].entries.append(ListEntry(variants: [device]))
		}

		if combineVariants {
			for s in sections.indices {
				for e in sections[s].entries.indices {
					sections[s].entries[e].normalise(currentDeviceID: currentDeviceID)
				}
			}
		}
		return sections
	}

	@ViewBuilder private func rows(selectable: Bool) -> some View {
		let currentDeviceID = catalogue.currentDevice?.id
		ForEach(yearSections) { section in
			Section {
				ForEach(section.entries) { entry in
					listRow(entry, selectable: selectable, currentDeviceID: currentDeviceID)
				}
			} header: {
				Text(section.title)
			}
		}
	}

	@ViewBuilder private func listRow(_ entry: ListEntry, selectable: Bool, currentDeviceID: String?) -> some View {
		let device = entry.primary
		let isBookmarked = entry.variants.contains { saved.isBookmarked($0) }
		let isOwned = entry.variants.contains { saved.isOwned($0, currentDeviceID: currentDeviceID) }
		let isCurrent = entry.variants.contains { $0.id == currentDeviceID }
		let route = Route.device(device.id)
		let row = DeviceRow(
			device: device,
			title: entry.title,
			detail: isCurrent ? "This Device" : (entry.isCombined ? "\(entry.variants.count) variants" : nil),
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
		.pickable(route, enabled: selectable)
	}
}

/// The devices released in one year, shown under that year's heading.
private struct YearSection: Identifiable {
	let year: Int?
	var entries: [ListEntry]

	var id: Int? { year }
	var title: String { year.map { String($0) } ?? "Unknown Year" }
}

/// One row in the list: either a single device or several variants combined under their shared name.
private struct ListEntry: Identifiable {
	var variants: [Device]
	private(set) var primary: Device

	init(variants: [Device]) {
		self.variants = variants
		primary = variants[0]
	}

	var id: String { isCombined ? "group.\(primary.variantGroup?.id ?? primary.id)" : primary.id }
	var isCombined: Bool { variants.count > 1 }
	var title: String { isCombined ? (primary.variantGroup?.name ?? primary.name) : primary.name }

	mutating func normalise(currentDeviceID: String?) {
		guard variants.count > 1 else { return }
		variants.sort {
			($0.variantGroup?.label ?? $0.name).localizedStandardCompare($1.variantGroup?.label ?? $1.name) == .orderedAscending
		}
		primary = variants.first { $0.id == currentDeviceID } ?? variants[0]
	}
}

struct DeviceRow: View {
	let device: Device
	var title: String?
	var detail: String?
	var isBookmarked = false
	var isOwned = false
	var isCurrentDevice = false

	var body: some View {
		CatalogueRow(
			title: title ?? device.name,
			detail: detail ?? (isCurrentDevice ? "This Device" : nil),
			isOwned: isOwned,
			isBookmarked: isBookmarked
		) { _ in
			DeviceArt(device: device)
		}
	}
}

/// The product image, or a symbol that stands in until there's one.
struct DeviceArt: View {
	let device: Device

	var body: some View {
		Group {
			if let asset = device.imageAsset {
				Image(asset, bundle: PomologyAssets.bundle(for: asset))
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
	@Environment(\.openWindow) private var openWindow
	@Environment(\.supportsMultipleWindows) private var supportsMultipleWindows
	@Environment(Browser.self) private var browser
	let device: Device
	var variants: [Device] = []

	var body: some View {
		BookmarkButton(item: device)
		OwnActions(item: device, isCurrentDevice: device.id == catalogue.currentDevice?.id)
		compareButton()
		if supportsMultipleWindows {
			Button("Open in New Window", systemImage: "macwindow.badge.plus") {
				openWindow(id: "page", value: Route.device(device.id))
			}
		}
		if variants.count > 1 {
			Section("Variants") {
				ForEach(variants) { variant in
					Text(variant.variantGroup?.label ?? variant.name)
				}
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
