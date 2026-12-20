import AppIntents
import Defaults
import SwiftUI

struct DeviceView: View {
	static let pageSpace = "devicePage"
	/// Shown by the status tag's history rather than in the header.
	private static let statusHistoryKeys: Set<String> = ["announced", "released", "discontinued", "serviceStatus", "productAnnounced", "productReleased", "productDiscontinued"]

	struct Section: Identifiable, Hashable {
		let id: String
		let title: String
		let symbol: String
	}

	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Environment(\.screenScope) private var scope
	@Namespace private var art
	@Environment(SavedLibrary.self) private var saved
	@Default(.showsRail) private var showsRail
	@Default(.showsWikipedia) private var showsWikipedia
	@Default(.units) private var units
	@State private var scroll = DevicePageScroll()
	@State private var owningDevice: Device?
	@State private var sharingDevice: Device?
	@State private var selectedVariantID: String?
	/// The finishes are out under the photo.
	@State private var picksFinish = false
	let device: Device

	private var activeDevice: Device {
		selectedVariantID.flatMap(catalogue.device) ?? device
	}

	/// The finish the photo shows: the last one picked, here or in the ownership sheet. Another size keeps it when it has it.
	private var shownFinishID: Binding<String?> {
		Binding { browser.shownFinishes[device.id] } set: { browser.shownFinishes[device.id] = $0 }
	}

	private func shownFinish(of shown: Device) -> Finish? {
		shown.finishes.first { $0.id == shownFinishID.wrappedValue } ?? shown.finishes.first
	}

	private var pageKey: String { "\(scope)/device.\(activeDevice.id)" }

	var body: some View {
		let shown = activeDevice
		let sections = visibleSections(for: shown)
		ScrollViewReader { page in
			ScrollView {
				// Not lazy: making each section as it came into view made scrolling stutter.
				VStack(alignment: .leading, spacing: 40) {
					ForEach(sections) { section in
						content(for: section, of: shown)
							.id(section.id)
					}
				}
				.scrollTargetLayout()
				.padding(.bottom)
			}
			.scrollPosition(id: Binding { scroll.section } set: { scroll.section = $0 }, anchor: .top)
			.detailHeaderScroll()
			.overlay(alignment: .trailing) {
				if showsRail {
					DevicePageRail(scroll: scroll, page: shown.id, sections: sections) { id in
						// Scrolls even when the section is already current but partly scrolled past.
						withAnimation(reduceMotion ? nil : .snappy) {
							page.scrollTo(id, anchor: .top)
							scroll.section = id
						}
					}
				}
			}
			.overlay {
				DevicePageFinishes(
					scroll: scroll,
					isOpen: picksFinish,
					finishes: shown.finishes,
					selectedID: shownFinish(of: shown)?.id,
					choose: { shownFinishID.wrappedValue = $0.id },
					close: { picksFinish = false }
				)
			}
			.onScrollPhaseChange { _, phase in
				if phase != .idle { picksFinish = false }
			}
			.haptic(.selection, trigger: shownFinish(of: shown)?.id, on: shown.id)
			.coordinateSpace(name: Self.pageSpace)
			// The page stays and takes on the next device, which is much quicker than making another.
			.onChange(of: device.id) {
				selectedVariantID = nil
				picksFinish = false
				owningDevice = nil
				sharingDevice = nil
				scroll.section = nil
				page.scrollTo("top", anchor: .top)
			}
			.onChange(of: selectedVariantID) {
				owningDevice = nil
				sharingDevice = nil
			}
		}
		.toolbar { actions(for: shown) }
		// Lets Siri resolve "this" and "how heavy is it" to the device on screen.
		.appEntityIdentifier(EntityIdentifier(for: DeviceEntity.self, identifier: shown.id))
		.sheet(item: $owningDevice) { device in
			NavigationStack { OwnDeviceView(finishID: shownFinishID, device: device, namespace: art) }
				.hidesTabBar()
		}
		.sheet(item: $sharingDevice) { device in
			ShareCardSheet(title: device.name, finishes: device.finishes) { style, finish in
				DeviceShareCard(
					device: device,
					finish: finish,
					style: style,
					catalogue: catalogue,
					formatter: SpecFormatter(units: units, catalogue: catalogue)
				)
			}
			.shareCardZoom("share-\(device.id)", in: art)
		}
		.onAppear {
			if let sheet = browser.openSheet, sheet.page == pageKey {
				owningDevice = catalogue.device(sheet.item)
			}
		}
		// Another tab, or another page over this one.
		.onDisappear { picksFinish = false }
		.task(id: picksFinish) {
			if picksFinish { await loadPhotos(of: shown) }
		}
		.onChange(of: owningDevice?.id) { _, newValue in
			if newValue != nil { picksFinish = false }
			browser.setSheet(newValue, on: pageKey)
		}
	}

	/// Gets every finish's photo ready, so each pick swaps straight to it.
	private func loadPhotos(of shown: Device) async {
		for asset in shown.finishes.compactMap({ shown.image(for: $0.name)?.asset }) where !Task.isCancelled {
			// The showcase is always white, so it's always the light photo.
			_ = await CatalogueImages.image(for: CatalogueImages.Key(asset: asset, dark: false, quality: .large))
		}
	}

	// MARK: Sections

	private func visibleSections(for shown: Device) -> [Section] {
		var result = [Section(id: "top", title: shown.name, symbol: shown.symbol)]
		if !shown.whatChanged.isEmpty {
			result.append(Section(id: "whatChanged", title: shown.predecessor == nil ? "What's New" : "What Changed", symbol: "wand.and.sparkles"))
		}
		let rows = catalogue.rows(for: shown)
		for section in catalogue.sections where section.id != "overview" && section.id != "more" {
			if rows.contains(where: { $0.property.section == section.id }) {
				result.append(Section(id: section.id, title: section.title, symbol: section.symbol))
			}
		}
		// Models can arrive in a download while the page is open.
		_ = CatalogueStore.shared.state?.modelIndex
		if !CatalogueModels.options(for: shown).isEmpty {
			result.append(Section(id: "model", title: "View in 3D", symbol: "view.3d"))
		}
		if !catalogue.wallpapers(for: shown).isEmpty {
			result.append(Section(id: "wallpapers", title: "Wallpapers", symbol: "photo.on.rectangle.angled"))
		}
		if shown.notes != nil || (showsWikipedia && shown.wikipedia != nil) {
			result.append(Section(id: "about", title: "About", symbol: "text.book.closed"))
		}
		if let more = catalogue.sections.first(where: { $0.id == "more" }) {
			result.append(Section(id: more.id, title: more.title, symbol: more.symbol))
		}
		return result
	}

	@ViewBuilder private func content(for section: Section, of shown: Device) -> some View {
		switch section.id {
			case "top":
				header(for: shown)
			case "whatChanged":
				titled(section) {
					VStack(alignment: .leading, spacing: 14) {
						ForEach(shown.whatChanged, id: \.self) { change in
							Label {
								Text(change.text)
							} icon: {
								Image(systemName: change.symbol).foregroundStyle(.tint)
							}
						}
					}
					.labelReservedIconWidth(26)
				}
			case "wallpapers":
				column(alignment: .leading) {
					WallpapersButton(wallpapers: catalogue.wallpapers(for: shown))
				}
			case "model":
				column(alignment: .leading) {
					ModelViewerCard(device: shown)
						.id(shown.id)
				}
			case "about":
				titled(section) { about(for: shown) }
			default:
				titled(section) {
					SpecRows(
						rows: catalogue.rows(for: shown).filter { $0.property.section == section.id },
						collapsesAdvanced: true,
						collapsesWhenAllHidden: true
					)
				}
		}
	}

	private func titled(_ section: Section, @ViewBuilder content: () -> some View) -> some View {
		column(alignment: .leading) {
			VStack(alignment: .leading, spacing: 14) {
				Label(section.title, systemImage: section.symbol)
					.font(.title2.bold())
					.accessibilityAddTraits(.isHeader)
				content()
			}
		}
	}

	private func column(alignment: Alignment, @ViewBuilder content: () -> some View) -> some View {
		content()
			.frame(maxWidth: 680, alignment: alignment)
			.padding(.leading, 20)
			.padding(.trailing, showsRail ? 50 : 20)
			.frame(maxWidth: .infinity)
	}

	private func header(for shown: Device) -> some View {
		VStack(spacing: 20) {
			let finish = shownFinish(of: shown)
			let hasChoice = shown.finishes.count > 1
			DetailHeader(
				hasRail: showsRail,
				title: shown.name,
				finishes: shown.finishes.map(\.name),
				bottomChanged: { [scroll] in scroll.whiteBottom = $0 },
				showcaseTapped: hasChoice ? { picksFinish.toggle() } : nil
			) {
				FinishPhoto(device: shown, finish: finish)
					// Another device starts with its own photo, rather than swapping from this one's.
					.id(shown.id)
					.frame(maxWidth: .infinity, maxHeight: .infinity)
					.deviceArtSource("art-\(shown.id)", in: art)
					.accessibilityElement()
					.accessibilityLabel([shown.name, finish?.name].compactMap(\.self).joined(separator: ", "))
					.accessibilityHint(hasChoice ? "Shows its colours" : "")
					.accessibilityAddTraits(hasChoice ? [.isImage, .isButton] : .isImage)
					.accessibilityAction { if hasChoice { picksFinish.toggle() } }
			} subtitle: {
				StatusHistoryButton(device: shown)
					.padding(.vertical, 2)
				if let previous = shown.predecessor.flatMap(catalogue.device) {
					RouteLink(route: .device(previous.id)) {
						Text("Replaced \(previous.name)")
					}
				}
			}
			column(alignment: .center) {
				// The status tag opens their history, so these dates and the service status don't repeat here.
				SpecRows(rows: catalogue.rows(for: shown).filter { $0.property.section == "overview" && !Self.statusHistoryKeys.contains($0.property.key) })
			}
		}
	}

	private func about(for shown: Device) -> some View {
		VStack(alignment: .leading, spacing: 16) {
			if let notes = shown.notes {
				Text(notes).fontDesign(.serif)
			}
			if showsWikipedia, let wikipedia = shown.wikipedia {
				Text(wikipedia.text)
					.fontDesign(.serif)
					.lineSpacing(4)
					.textSelection(.enabled)
				// Wikipedia's licence asks for credit and a link to the licence.
				Text("From [Wikipedia](\(wikipedia.revision.absoluteString)), [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/)")
					.font(.caption)
					.foregroundStyle(.secondary)
			}
		}
	}

	// MARK: Toolbar

	@ToolbarContentBuilder private func actions(for shown: Device) -> some ToolbarContent {
		let currentDeviceID = catalogue.currentDevice?.id
		let isCurrent = shown.id == currentDeviceID
		let isBookmarked = saved.isBookmarked(shown)
		let isOwned = saved.isOwned(shown, currentDeviceID: currentDeviceID)
		let variants = catalogue.variants(of: shown)

		if variants.count > 1 {
			ToolbarItem(placement: .primaryAction) {
				Menu {
					ForEach(variants) { variant in
						Toggle(isOn: Binding {
							variant.id == shown.id
						} set: { isOn in
							if isOn { selectedVariantID = variant.id }
						}) {
							Text(variant.variantGroup?.label ?? variant.name)
						}
					}
				} label: {
					HStack(spacing: 4) {
						Text(shown.variantGroup?.label ?? shown.name)
						Image(systemName: "chevron.up.chevron.down")
							.font(.caption2)
							.foregroundStyle(.secondary)
					}
				}
				.haptic(.selection, trigger: shown.id)
			}
		}

		ToolbarItemGroup(placement: .primaryAction) {
			if isCurrent {
				// Already yours. Tapping only asks which colour, when there's more than one.
				Button("This Device", systemImage: "checkmark.seal.fill") { owningDevice = shown }
					.disabled(shown.colours.count == 1)
					.help("This is your current device")
			} else if isOwned {
				Button("I Don't Own This", systemImage: "checkmark.seal.fill") {
					saved.disown(shown)
				}
				.haptic(.success, trigger: isOwned, on: shown.id)
			} else {
				Button("I Own This", systemImage: "checkmark.seal") {
					// One colour needs no choice, so nothing to ask.
					if shown.colours.count == 1 {
						saved.own(shown, in: shown.colours[0])
					} else {
						owningDevice = shown
					}
				}
			}
			Button(isBookmarked ? "Remove Bookmark" : "Bookmark", systemImage: isBookmarked ? "bookmark.fill" : "bookmark") {
				saved.toggleBookmark(for: shown)
			}
			.haptic(.success, trigger: isBookmarked, on: shown.id)
		}

		ToolbarItem(placement: .primaryAction) {
			Menu {
				Button("Share Card", systemImage: "photo") {
					picksFinish = false
					sharingDevice = shown
				}
				ShareLink("Share Link", item: DeepLink.device(shown.id).url)
			} label: {
				Label("Share", systemImage: "square.and.arrow.up")
			}
			.help("Share this device")
			.accessibilityLabel("Share \(shown.name)")
		}
		#if os(iOS)
		.matchedTransitionSource(id: "share-\(shown.id)", in: art)
		#endif
	}
}

/// Where the page is scrolled to. It changes with every frame of a scroll, so only the views that follow it read it,
/// and the page's sections are never made again because of it.
@MainActor @Observable private final class DevicePageScroll {
	var section: String?
	/// Where the white showcase ends, in `DeviceView.pageSpace`.
	var whiteBottom: CGFloat = 400
}

private struct DevicePageRail: View {
	let scroll: DevicePageScroll
	let page: String
	let sections: [DeviceView.Section]
	let jump: (String) -> Void

	var body: some View {
		SectionRail(page: page, sections: sections, current: scroll.section, whiteBottom: scroll.whiteBottom, jump: jump)
	}
}

private struct DevicePageFinishes: View {
	let scroll: DevicePageScroll
	let isOpen: Bool
	let finishes: [Finish]
	let selectedID: String?
	let choose: (Finish) -> Void
	let close: () -> Void

	var body: some View {
		FinishPicker(isOpen: isOpen, finishes: finishes, selectedID: selectedID, top: scroll.whiteBottom, choose: choose, close: close)
	}
}
