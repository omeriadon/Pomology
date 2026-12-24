import Defaults
import SwiftUI

struct PartView: View {
	let part: Part

	var body: some View {
		if let chart = part.chart {
			PartBandFamilyScroll(part: part, chart: chart)
		} else {
			PartDetailScroll(part: part)
				.toolbar {
					if part.isSavable, part.type != .band {
						ToolbarItemGroup(placement: .primaryAction) {
							OwnActions(item: part)
							BookmarkButton(item: part)
						}
					}
				}
				.shareCardToolbar(.part(part.id), title: part.name, artwork: PartShareCard.artwork(for: part)) {
					PartShareCard(part: part)
				}
		}
	}
}

/// Band families are their own design: a heading, then a grid of photos in a wider column.
private struct PartBandFamilyScroll: View {
	let part: Part
	let chart: BandChart

	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 30) {
				BandFamilyView(part: part, chart: chart)
					.id(part.id)
				PartDetailsSection(part: part)
			}
			.frame(maxWidth: 960, alignment: .leading)
			.padding(20)
			.frame(maxWidth: .infinity)
		}
		.returnsToTop(for: part.id)
		.toolbarTitleView(part.name)
	}
}

private struct PartDetailScroll: View {
	@Environment(Browser.self) private var browser
	/// The same as on a device page: only the picker follows where the showcase ends.
	@State private var scroll = DevicePageScroll()
	/// The finishes are out under the photo.
	@State private var picksFinish: Bool
	let part: Part

	init(part: Part, picksFinish: Bool = false) {
		self.part = part
		_picksFinish = State(initialValue: picksFinish)
	}

	/// Empty unless there's more than one photographed colour to choose from.
	private var choices: [Finish] {
		let pictured = part.pictured
		return pictured.count > 1 ? pictured : []
	}

	private var shownFinish: Finish? {
		choices.first { $0.id == browser.shownFinishes[part.id] } ?? choices.first
	}

	var body: some View {
		ScrollView {
			VStack(spacing: 30) {
				PartHeaderView(part: part, scroll: scroll, choices: choices, finish: shownFinish, picksFinish: $picksFinish)
				VStack(alignment: .leading, spacing: 30) {
					// A chip's page opens on what's in it, which says more than a summary.
					if Part.Kind.chipKinds.contains(part.type) {
						ChipConfigurationsSection(part: part)
					} else {
						// A legacy machine is mostly its photos, so they come before its paragraph.
						if part.type == .legacy {
							LegacyPhotosView(part: part)
						}
						// The diagram on an Apple Pencil or iPad keyboard already says what its summary does.
						if part.type != .pencil, part.type != .keyboard {
							Text(part.summary)
								.lineSpacing(4)
						}
					}
					if part.type != .legacy {
						let _ = CatalogueStore.shared.state?.modelIndex
						ModelViewerCard(part: part)
						// The picker already shows every colour.
						if choices.isEmpty {
							PartGalleryView(part: part)
						}
					}
					PartDetailsSection(part: part)
				}
				.frame(maxWidth: 680, alignment: .leading)
				.padding(.horizontal, 20)
				.frame(maxWidth: .infinity)
			}
			.padding(.bottom, 20)
		}
		.detailHeaderScroll()
		.returnsToTop(for: part.id)
		.overlay {
			DevicePageFinishes(
				scroll: scroll,
				isOpen: picksFinish,
				finishes: choices,
				selectedID: shownFinish?.id,
				choose: { browser.shownFinishes[part.id] = $0.id },
				close: { picksFinish = false }
			)
		}
		.onScrollPhaseChange { _, phase in
			if phase != .idle { picksFinish = false }
		}
		.haptic(.selection, trigger: shownFinish?.id, on: part.id)
		.coordinateSpace(name: DeviceView.pageSpace)
		.onChange(of: part.id) { picksFinish = false }
		.onDisappear { picksFinish = false }
		.task(id: picksFinish) {
			if picksFinish { await loadPhotos() }
		}
	}

	/// Gets every finish's photo ready, so each pick swaps straight to it.
	private func loadPhotos() async {
		for asset in choices.compactMap({ part.imageAsset(for: $0) }) where !Task.isCancelled {
			// The showcase is always white, so it's always the light photo.
			_ = await CatalogueImages.image(for: CatalogueImages.Key(asset: asset, dark: false, quality: .large))
		}
	}
}

private struct PartHeaderView: View {
	@Environment(\.catalogue) private var catalogue
	let part: Part
	let scroll: DevicePageScroll
	let choices: [Finish]
	let finish: Finish?
	@Binding var picksFinish: Bool

	var body: some View {
		let hasChoice = !choices.isEmpty
		DetailHeader(
			title: part.name,
			// The picker names them instead.
			finishes: hasChoice ? [] : part.finishes?.map(\.name) ?? [],
			bottomChanged: hasChoice ? { [scroll] in scroll.whiteBottom = $0 } : nil,
			showcaseTapped: hasChoice ? { picksFinish.toggle() } : nil
		) {
			if Part.Kind.chipKinds.contains(part.type) {
				ChipArtwork(name: part.name, height: 150)
			} else if hasChoice {
				FinishPhoto(finish: finish) { PartArt(part: part, finish: $0, quality: .large) }
					// Another part starts with its own photo, rather than swapping from this one's.
					.id(part.id)
					.accessibilityElement()
					.accessibilityLabel([part.name, finish?.name].compactMap(\.self).joined(separator: ", "))
					.accessibilityHint("Shows its colours")
					.accessibilityAddTraits([.isImage, .isButton])
					.accessibilityAction { picksFinish.toggle() }
			} else {
				PartArt(part: part)
					// A symbol standing in for a photo would be huge at full size.
					.padding(part.imageAsset == nil ? 80 : 0)
			}
		} subtitle: {
			if let previous {
				RouteLink(route: .part(previous.id)) {
					HStack(spacing: 4) {
						Text("Replaced \(previous.name)")
						Image(systemName: "chevron.right")
							.imageScale(.small)
							.foregroundStyle(.tertiary)
							.accessibilityHidden(true)
					}
				}
			}
		}
	}

	private var previous: Part? {
		part.predecessor.flatMap { catalogue.parts[$0] }
	}
}

/// Every photo, when there's more than the one the header shows.
private struct PartGalleryView: View {
	let part: Part

	var body: some View {
		if let images = part.images, images.count > 1 {
			LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 14)], spacing: 14) {
				ForEach(images) { image in
					VStack(spacing: 6) {
						if let asset = image.asset {
							CatalogueImage(asset)
						} else {
							part.type.image
								.resizable()
								.scaledToFit()
								.foregroundStyle(.secondary)
						}
						if let finish = image.finish {
							Text(finish)
								.font(.caption)
								.foregroundStyle(.secondary)
								.lineLimit(1)
						}
					}
					.frame(height: 150)
				}
			}
		}
	}
}

/// A legacy machine's photos after the one in the header, shown large with their captions.
private struct LegacyPhotosView: View {
	let part: Part

	var body: some View {
		ForEach(part.images?.dropFirst() ?? []) { image in
			VStack(spacing: 8) {
				if let asset = image.asset {
					CatalogueImage(asset, quality: .large)
						.frame(height: 360)
						.accessibilityLabel(image.caption ?? part.name)
				}
				if let caption = image.caption {
					Text(caption)
						.font(.callout)
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.center)
				}
			}
			.frame(maxWidth: .infinity)
		}
	}
}

/// What follows the top of the page: specs, then links to everything related.
private struct PartDetailsSection: View {
	@Environment(\.catalogue) private var catalogue
	@Default(.region) private var region
	@Default(.units) private var units
	let part: Part

	var body: some View {
		let usedEntries = catalogue.devices(using: part)
		// A legacy machine has no boxes, so every spec is a row.
		let connectivity = part.type == .legacy ? nil : DeviceConnectivityFeatures(part: part, units: units)
		let dimensions = PartDimensionsGraphic(part: part)
		if dimensions.hasItems {
			dimensions
		}
		if let connectivity, connectivity.hasItems {
			connectivity
		}
		// What the chip's boxes already show isn't listed again.
		let boxes = ChipConfigurationsSection(part: part)
		if !part.specs.isEmpty {
			let excluded = boxes.shownKeys.union(connectivity?.shownKeys ?? []).union(dimensions.shownKeys)
			let remaining = rows(part.specs, prefix: part.id).filter { !excluded.contains($0.property.key) }
			SpecRows(rows: remaining, fallsBackWhenAllHidden: true, showsEverything: part.type == .legacy)
		}
		ForEach(boxes.hasItems ? [] : part.variants ?? []) { variant in
			VStack(alignment: .leading, spacing: 6) {
				Text("\(variant.name) Version").font(.headline)
				SpecRows(rows: rows(variant.specs, prefix: variant.id), fallsBackWhenAllHidden: true)
			}
		}

		if let costs = catalogue.repairs(for: part.id, in: region) {
			VStack(alignment: .leading, spacing: 14) {
				Text("Repair Costs")
					.font(.title2.bold())
					.accessibilityAddTraits(.isHeader)
				RepairCostsTable(costs: costs, region: region)
			}
		}
		if part.type == .chip {
			ChipPerformanceSection(part: part)
		}
		// Things you buy to go with a device list the range that works. Bands and what's inside a device list each one.
		if part.type != .band, Part.Kind.accessoryKinds.contains(part.type) || part.type == .accessory {
			CompatibleRangeList(ranges: catalogue.compatibleRanges(for: part))
		} else if !usedEntries.isEmpty {
			PartLinkList(title: "Used In", links: usedInLinks(for: usedEntries))
		}
		// A band family has no header link, so it lists what it replaced here.
		if part.chart != nil, let previous {
			PartLinkList(title: "Replaced", links: [(previous.name, .part(previous.id))])
		}
		let successors = catalogue.parts.values.filter { $0.predecessor == part.id }.sorted { $0.name < $1.name }
		if !successors.isEmpty {
			PartLinkList(title: "Replaced By", links: successors.map { ($0.name, .part($0.id)) })
		}
		if !siblings.isEmpty {
			PartLinkList(title: "Same Generation", links: siblings.map { ($0.name, .part($0.id)) })
		}
	}

	private var previous: Part? {
		part.predecessor.flatMap { catalogue.parts[$0] }
	}

	private func usedInLinks(for devices: [Device]) -> [(name: String, route: Route)] {
		devices.map { device in
			let label = versionName(for: device).map { "\(device.name) (\($0))" } ?? device.name
			return (label, .device(device.id))
		}
	}

	private func versionName(for device: Device) -> String? {
		// The device's own page says which version comes with which storage.
		guard !device.chipVersionDependsOnStorage else { return nil }
		return part.variants?.first { $0.id == device.specs["chip"]?.variant }?.name
	}

	/// Siblings only need listing on one of the two parts. Both pages show the link.
	private var siblings: [Part] {
		catalogue.parts.values
			.filter { $0.siblings?.contains(part.id) == true || part.siblings?.contains($0.id) == true }
			.sorted { $0.name < $1.name }
	}

	private func rows(_ specs: [String: Spec], prefix: String) -> [SpecRow] {
		catalogue.properties.compactMap { property in
			specs[property.key].map { spec in
				let label = property.key == "displayRefreshRate" ? "ProMotion" : property.label
				return SpecRow(id: "\(prefix).\(property.key)", label: label, group: nil, property: property, spec: spec, source: spec.evidence?.first.flatMap { part.sources[$0.source] })
			}
		}
	}
}

private struct PartLinkList: View {
	let title: String
	let links: [(name: String, route: Route)]

	var body: some View {
		VStack(alignment: .leading, spacing: 0) {
			Text(title)
				.font(.title2.bold())
				.padding(.bottom, 6)
				.accessibilityAddTraits(.isHeader)
			ForEach(links, id: \.route) { link in
				RouteLink(route: link.route) {
					HStack {
						Text(link.name)
						Spacer()
						Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(.tertiary)
					}
					.padding(.vertical, 10)
					.contentShape(.rect)
				}
				.buttonStyle(.plain)
				if link.route != links.last?.route { Divider() }
			}
		}
	}
}

/// The range of devices in each product family that work with a part, such as "iPad Pro (M4) and later".
private struct CompatibleRangeList: View {
	let ranges: [Catalogue.CompatibleRange]

	var body: some View {
		if !ranges.isEmpty {
			VStack(alignment: .leading, spacing: 0) {
				Text("Compatible With")
					.font(.title2.bold())
					.padding(.bottom, 6)
					.accessibilityAddTraits(.isHeader)
				ForEach(ranges) { range in
					HStack(spacing: 10) {
						if let last = range.last, !range.includesNewest {
							link(range.first, title: range.first.name)
							Text(verbatim: "–")
								.foregroundStyle(.secondary)
							link(last, title: last.name)
						} else if range.last != nil {
							link(range.first, title: String(localized: "\(range.first.name) and later"))
						} else {
							link(range.first, title: range.first.name)
						}
						Spacer(minLength: 0)
					}
					if range.id != ranges.last?.id { Divider() }
				}
			}
		}
	}

	private func link(_ release: Catalogue.CompatibleRange.Release, title: String) -> some View {
		RouteLink(route: .device(release.deviceID)) {
			HStack(spacing: 4) {
				Text(title)
					.multilineTextAlignment(.leading)
				Image(systemName: "chevron.right")
					.imageScale(.small)
					.foregroundStyle(.tertiary)
					.accessibilityHidden(true)
			}
			.padding(.vertical, 10)
			.contentShape(.rect)
		}
		.buttonStyle(.plain)
	}
}

#Preview("iPad keyboard") {
	PartPreview(id: "magic-keyboard-for-ipad-pro-13-inch-m4")
}

#Preview("Smart Keyboard") {
	PartPreview(id: "smart-keyboard-for-ipad-pro-12-9-inch")
}

#Preview("Magic Keyboard") {
	PartPreview(id: "magic-keyboard-with-touch-id-usb-c")
}

#Preview("Finish picker") {
	PartPreview(id: "magic-keyboard-for-ipad-pro-13-inch-m4", picksFinish: true)
}

private struct PartPreview: View {
	@Environment(\.catalogue) private var catalogue
	let id: String
	var picksFinish = false

	var body: some View {
		if let part = catalogue.parts[id] {
			NavigationStack {
				PartDetailScroll(part: part, picksFinish: picksFinish)
			}
			.environment(Browser())
		}
	}
}
