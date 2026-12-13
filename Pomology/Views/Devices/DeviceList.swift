import Defaults
import SwiftData
import SwiftUI

struct DeviceList: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.modelContext) private var context
	@Environment(Browser.self) private var browser
	@Query private var saved: [SavedDevice]
	let groups: [DeviceGroup]
	var selection: Binding<Route?>?

	var body: some View {
		Group {
			if let selection {
				List(selection: selection) {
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
	}

	@ViewBuilder private func rows(selectable: Bool) -> some View {
		let currentDeviceID = catalogue.currentDevice?.id
		ForEach(groups) { group in
			let preferred = saved.preferredVariant(in: group, currentDeviceID: currentDeviceID)
			let isBookmarked = saved.isBookmarked(group)
			let isOwned = saved.isAnyOwned(in: group, currentDeviceID: currentDeviceID)
			let isCurrent = group.variants.contains { $0.id == currentDeviceID }
			let selectionRoute = Route.device(group.primary.id)
			let linkRoute = Route.device(preferred.id)
			let row = DeviceRow(
				group: group,
				isBookmarked: isBookmarked,
				isOwned: isOwned,
				isCurrentDevice: isCurrent
			)
			Group {
				if selectable {
					row
				} else {
					NavigationLink(value: linkRoute) { row }
				}
			}
			.swipeActions(edge: .trailing) {
				Button(isBookmarked ? "Remove Bookmark" : "Bookmark", systemImage: isBookmarked ? "bookmark.slash" : "bookmark") {
					saved.toggleBookmark(for: group, in: context)
				}
				.tint(.orange)
			}
			.swipeActions(edge: .leading) {
				let isCompared = browser.isCompared(preferred)
				Button("Compare", systemImage: "square.split.2x1") { browser.toggleCompared(preferred) }
					.tint(.blue)
					.disabled(!browser.canCompareMore(for: preferred) && !isCompared)
			}
			.contextMenu { DeviceActions(group: group) }
			.selectionTag(selectionRoute, enabled: selectable)
		}
	}
}

extension View {
	@ViewBuilder func selectionTag(_ route: Route, enabled: Bool) -> some View {
		if enabled {
			tag(route)
		} else {
			self
		}
	}
}

struct DeviceRow: View {
	@Environment(\.catalogue) private var catalogue
	@Default(.showsAdvanced) private var showsAdvanced
	@Default(.units) private var units
	let group: DeviceGroup
	var titleOverride: String?
	var isBookmarked = false
	var isOwned = false
	var isCurrentDevice = false

	var body: some View {
		let formatter = SpecFormatter(units: units, catalogue: catalogue)
		let chipNames = group.variants.compactMap { $0.chipID.flatMap { catalogue.parts[$0]?.name } }
			.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
		HStack(spacing: 14) {
			DeviceArt(device: group.primary)
				.frame(width: 44, height: 54)
			VStack(alignment: .leading, spacing: 3) {
				HStack(spacing: 6) {
					Text(titleOverride ?? group.name).font(.headline)
					if isOwned {
						Image(systemName: "checkmark.seal.fill")
							.font(.caption)
							.foregroundStyle(.tint)
							.accessibilityLabel("Owned")
					}
					if isBookmarked {
						Image(systemName: "bookmark.fill")
							.font(.caption)
							.foregroundStyle(.orange)
							.accessibilityLabel("Bookmarked")
					}
					if isCurrentDevice {
						Text("This Device")
							.font(.caption)
							.foregroundStyle(.secondary)
					}
				}
				HStack(spacing: 10) {
					if let year = group.year { Text(String(year)).monospaced() }
					if !chipNames.isEmpty {
						Text(chipNames.joined(separator: " / "))
					}
					if titleOverride == nil, group.hasMultipleSizes {
						Text(group.variants.compactMap(\.sizeLabel).joined(separator: " · "))
					}
				}
				.font(.subheadline)
				.foregroundStyle(.secondary)
				if showsAdvanced {
					ViewThatFits(in: .horizontal) {
						HStack(spacing: 10) { details(formatter) }
						VStack(alignment: .leading, spacing: 2) { details(formatter) }
					}
					.font(.caption)
					.foregroundStyle(.secondary)
				}
			}
		}
		.padding(.vertical, 4)
	}

	private func details(_ formatter: SpecFormatter) -> some View {
		ForEach(["screen.0.screenSize", "ram", "weight", "videoPlayback"], id: \.self) { id in
			if group.variants.contains(where: { catalogue.row(id, for: $0)?.isKnown == true }) {
				let label = catalogue.row(id, for: group.primary)?.label ?? id
				formatter.text(rowID: id, for: group)
					.accessibilityLabel("\(label): \(formatter.plain(rowID: id, for: group))")
			}
		}
	}
}

/// The product image, or a symbol that stands in until there's one.
struct DeviceArt: View {
	let device: Device

	var body: some View {
		Group {
			if let asset = device.imageAsset {
				Image(asset)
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
	@Environment(\.modelContext) private var context
	@Environment(\.openWindow) private var openWindow
	@Environment(\.supportsMultipleWindows) private var supportsMultipleWindows
	@Environment(Browser.self) private var browser
	@Query private var saved: [SavedDevice]
	let group: DeviceGroup
	var focusedDevice: Device?

	var body: some View {
		let currentDeviceID = catalogue.currentDevice?.id
		let target = focusedDevice ?? saved.preferredVariant(in: group, currentDeviceID: currentDeviceID)
		let isBookmarked = saved.isBookmarked(group)
		Button(isBookmarked ? "Remove Bookmark" : "Bookmark", systemImage: isBookmarked ? "bookmark.slash" : "bookmark") {
			saved.toggleBookmark(for: group, in: context)
		}
		if let focusedDevice {
			ownButton(for: focusedDevice, currentDeviceID: currentDeviceID)
			compareButton(for: focusedDevice)
		} else if group.hasMultipleSizes {
			Menu("Devices I Own", systemImage: "checkmark.seal") {
				ForEach(group.variants) { variant in
					ownButton(for: variant, label: variant.sizeLabel ?? variant.name, currentDeviceID: currentDeviceID)
				}
			}
			Menu("Compare", systemImage: "square.split.2x1") {
				ForEach(group.variants) { variant in
					compareButton(for: variant, label: variant.sizeLabel ?? variant.name)
				}
			}
		} else {
			ownButton(for: target, currentDeviceID: currentDeviceID)
			compareButton(for: target)
		}
		if supportsMultipleWindows {
			Button("Open in New Window", systemImage: "macwindow.badge.plus") {
				openWindow(id: "device", value: target.id)
			}
		}
	}

	@ViewBuilder private func ownButton(for device: Device, label: String? = nil, currentDeviceID: String?) -> some View {
		let isCurrent = device.id == currentDeviceID
		let isOwned = saved.isOwned(device, currentDeviceID: currentDeviceID)
		if isCurrent {
			Button(label.map { "\($0) (This Device)" } ?? "This Device", systemImage: "checkmark.seal.fill") {}
				.disabled(true)
		} else {
			let title = label ?? (isOwned ? "I Don't Own This" : "I Own This")
			let symbol = isOwned ? "checkmark.seal.fill" : "checkmark.seal"
			Button(title, systemImage: symbol) {
				saved.toggleOwned(for: device, currentDeviceID: currentDeviceID, in: context)
			}
		}
	}

	@ViewBuilder private func compareButton(for device: Device, label: String? = nil) -> some View {
		let isCompared = browser.isCompared(device)
		let title = label ?? (isCompared ? "Remove from Compare" : "Add to Compare")
		let symbol = label != nil ? (isCompared ? "checkmark" : "square.split.2x1") : "square.split.2x1"
		Button(title, systemImage: symbol) {
			browser.toggleCompared(device)
		}
		.disabled(!isCompared && !browser.canCompareMore(for: device))
	}
}
