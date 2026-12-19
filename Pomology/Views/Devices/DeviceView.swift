import AppIntents
import Defaults
import SwiftUI

struct DeviceView: View {
	static let pageSpace = "devicePage"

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
	@State private var currentSection: String?
	@State private var owningDevice: Device?
	@State private var sharingDevice: Device?
	@State private var selectedVariantID: String?
	@State private var whiteBottom: CGFloat = 400
	let device: Device

	private var activeDevice: Device {
		selectedVariantID.flatMap(catalogue.device) ?? device
	}

	private var pageKey: String { "\(scope)/device.\(activeDevice.id)" }

	var body: some View {
		let shown = activeDevice
		let sections = visibleSections(for: shown)
		ScrollViewReader { page in
			ScrollView {
				// Sections are only made as they come into view. Making a whole page up front is what held up each click.
				LazyVStack(alignment: .leading, spacing: 40) {
					ForEach(sections) { section in
						content(for: section, of: shown)
							.id(section.id)
					}
				}
				.scrollTargetLayout()
				.padding(.bottom)
			}
			.scrollPosition(id: $currentSection, anchor: .top)
			.detailHeaderScroll()
			.overlay(alignment: .trailing) {
				if showsRail {
					SectionRail(page: shown.id, sections: sections, current: currentSection, whiteBottom: whiteBottom) { id in
						// Scrolls even when the section is already current but partly scrolled past.
						withAnimation(reduceMotion ? nil : .snappy) {
							page.scrollTo(id, anchor: .top)
							currentSection = id
						}
					}
				}
			}
			.coordinateSpace(name: Self.pageSpace)
			// The page stays and takes on the next device, which is much quicker than making another.
			.onChange(of: device.id) {
				selectedVariantID = nil
				owningDevice = nil
				sharingDevice = nil
				currentSection = nil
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
			NavigationStack { OwnDeviceView(device: device, namespace: art) }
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
		.onChange(of: owningDevice?.id) { _, newValue in
			browser.setSheet(newValue, on: pageKey)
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
				titled(section) {
					WallpaperSectionGrid(wallpapers: catalogue.wallpapers(for: shown))
				}
			case "about":
				titled(section) { about(for: shown) }
			default:
				titled(section) {
					SpecRows(rows: catalogue.rows(for: shown).filter { $0.property.section == section.id }, collapsesAdvanced: true)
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
			DetailHeader(hasRail: showsRail, title: shown.name, finishes: shown.finishes.map(\.name), bottomChanged: { whiteBottom = $0 }) {
				DevicePhoto(device: shown, finish: shown.finishes.first)
					.frame(maxWidth: .infinity, maxHeight: .infinity)
					.deviceArtSource("art-\(shown.id)", in: art)
			} subtitle: {
				StatusBadge(status: catalogue.status(of: shown))
					.padding(.vertical, 2)
				if let previous = shown.predecessor.flatMap(catalogue.device) {
					RouteLink(route: .device(previous.id)) {
						Text("Replaced \(previous.name)")
					}
				}
			}
			column(alignment: .center) {
				VStack(alignment: .leading, spacing: 0) {
					SpecRows(rows: catalogue.rows(for: shown).filter { $0.property.section == "overview" })
					if let updates = catalogue.updatesLeft(for: shown) {
						Divider()
						UpdatesLeftRow(updates: updates)
					}
				}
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

		let _ = CatalogueStore.shared.state?.modelIndex
		if !CatalogueModels.options(for: shown).isEmpty {
			ToolbarItem(placement: .primaryAction) {
				ModelViewerButton(device: shown)
			}
		}

		ToolbarItem(placement: .primaryAction) {
			Button("Share Card", systemImage: "square.and.arrow.up") {
				sharingDevice = shown
			}
			.help("Share a card for this device")
			.accessibilityLabel("Share a card for \(shown.name)")
		}
		#if os(iOS)
		.matchedTransitionSource(id: "share-\(shown.id)", in: art)
		#endif
	}
}
