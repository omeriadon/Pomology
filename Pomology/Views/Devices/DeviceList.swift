import Defaults
import PomologyAssets
import SwiftUI

struct DeviceList: View {
	@Environment(\.catalogue) private var catalogue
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
		var years: [Int?] = []
		var devicesByYear: [Int?: [Device]] = [:]
		for device in devices {
			if devicesByYear[device.year] == nil { years.append(device.year) }
			devicesByYear[device.year, default: []].append(device)
		}
		return years.map { year in
			YearSection(
				year: year,
				entries: DeviceEntry.rows(for: devicesByYear[year] ?? [], combine: combineVariants, currentDeviceID: currentDeviceID)
			)
		}
	}

	private func rows(selectable: Bool) -> some View {
		ForEach(yearSections) { section in
			Section {
				ForEach(section.entries) { entry in
					DeviceListRow(entry: entry, selectable: selectable)
				}
			} header: {
				Text(section.title)
			}
		}
	}
}

/// The devices released in one year, shown under that year's heading.
private struct YearSection: Identifiable {
	let year: Int?
	var entries: [DeviceEntry]

	var id: Int? { year }
	var title: String { year.map { String($0) } ?? "Unknown Year" }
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
