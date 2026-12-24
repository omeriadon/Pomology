import Defaults
import SwiftUI

struct DeviceView: View {
	static let pageSpace = "devicePage"

	struct Section: Identifiable, Hashable {
		let id: String
		let title: String
		let symbol: String
		var isCustomSymbol = false
	}

	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Environment(\.screenScope) private var scope
	@Namespace private var art
	@SpecVisibilitySetting private var specVisibility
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
		DevicePageScrollView(
			deviceID: device.id,
			shown: shown,
			sections: sections,
			art: art,
			scroll: scroll,
			finish: shownFinish(of: shown),
			picksFinish: $picksFinish,
			chooseFinish: { shownFinishID.wrappedValue = $0.id }
		)
		// The page stays and takes on the next device, which is much quicker than making another.
		.onChange(of: device.id) {
			selectedVariantID = nil
			picksFinish = false
			owningDevice = nil
			sharingDevice = nil
		}
		.onChange(of: selectedVariantID) {
			owningDevice = nil
			sharingDevice = nil
		}
		.toolbar {
			DevicePageToolbar(
				shown: shown,
				selectedVariantID: $selectedVariantID,
				owningDevice: $owningDevice,
				sharingDevice: $sharingDevice,
				picksFinish: $picksFinish
			)
		}
		.deviceOnScreen(shown.id)
		.sheet(item: $owningDevice) { device in
			NavigationStack { OwnDeviceView(finishID: shownFinishID, device: device, namespace: art) }
				.hidesTabBar()
		}
		.sheet(item: $sharingDevice) { device in
			ShareCardSheet(
				title: device.name,
				link: .device(device.id),
				finishes: device.finishes,
				initialFinishID: shownFinishID.wrappedValue,
				artwork: { finish in [ShareCardPhoto.artwork(for: device, finish: finish)].compactMap(\.self) }
			) { finish in
				DeviceShareCard(device: device, finish: finish)
			}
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
		let allRows = catalogue.rows(for: shown).filter { !SpecVisibility.isAlwaysHidden($0.property) }
		let visibleRows = allRows.filter { specVisibility.isVisible($0.property) }
		let hasDedicatedPortsSection = allRows.contains { $0.property.section == "ports" }
		let hasDrawing = shown.category != "ipod"
		let hasDesignVisual = (shown.specs["height"]?.value.number != nil && shown.specs["width"]?.value.number != nil)
			|| (hasDrawing && !hasDedicatedPortsSection && (!shown.buttonItems.isEmpty || !shown.portItems.isEmpty))
		let hasCameraVisual = !shown.cameras.isEmpty || DeviceCameraFeatures(device: shown).hasItems
		let hasDisplayVisual = DeviceDisplayDiagram(device: shown).hasItems
		let hasConnectivityVisual = DeviceConnectivityFeatures(device: shown).hasItems
		let hasSafetyVisual = DeviceSafetyFeatures(device: shown).hasItems
		let hasSensorVisual = DeviceSensorFeatures(device: shown).hasItems
		let hasPortsVisual = hasDedicatedPortsSection && !shown.portItems.isEmpty
		let hasBatteryVisual = DeviceBatteryDiagram(device: shown).hasItems
		for section in catalogue.sections where section.id != "overview" && section.id != "more" {
			let hasVisual = switch section.id {
				case "design": hasDesignVisual
				case "cameras": hasCameraVisual
				case "display": hasDisplayVisual
				case "connectivity": hasConnectivityVisual
				case "safety": hasSafetyVisual
				case "health" where shown.category == "watch": hasSensorVisual
				case "ports": hasPortsVisual
				case "battery": hasBatteryVisual
				case let id where shown.category == "homepod" && DeviceConnectivityFeatures.homePodSections.contains(id):
					DeviceConnectivityFeatures(homePod: shown, rows: allRows.filter { $0.property.section == id }).hasItems
				case let id where shown.category == "airpods" && DeviceConnectivityFeatures.airPodsSections.contains(id):
					DeviceConnectivityFeatures(airPodsRows: allRows.filter { $0.property.section == id }).hasItems
				default: false
			}
			if hasVisual || visibleRows.contains(where: { $0.property.section == section.id }) {
				result.append(Section(id: section.id, title: section.title(for: [shown]), symbol: section.symbol))
			}
		}
		// Models can arrive in a download while the page is open.
		_ = CatalogueStore.shared.state?.modelIndex
		if CatalogueModels.resolved(for: shown, variants: catalogue.variants(of: shown)) != nil {
			result.append(Section(id: "model", title: "View in 3D", symbol: "view.3d"))
		}
		if !catalogue.wallpapers(for: shown).isEmpty {
			result.append(Section(id: "wallpapers", title: "Wallpapers", symbol: "photo.on.rectangle.angled"))
		}
		if let event = catalogue.event(for: shown) {
			let isKeynote = event.format == .keynote
			result.append(Section(
				id: "event",
				title: isKeynote ? "Apple Event" : "Press Release",
				symbol: isKeynote ? AppTab.eventsSymbol : "newspaper",
				isCustomSymbol: isKeynote
			))
		}
		if let more = catalogue.sections.first(where: { $0.id == "more" }),
		   visibleRows.contains(where: { $0.property.section == "more" })
		{
			result.append(Section(id: more.id, title: more.title, symbol: more.symbol))
		}
		return result
	}
}

private struct DevicePageScrollView: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	let deviceID: String
	let shown: Device
	let sections: [DeviceView.Section]
	let art: Namespace.ID
	let scroll: DevicePageScroll
	let finish: Finish?
	@Binding var picksFinish: Bool
	let chooseFinish: (Finish) -> Void

	var body: some View {
		ScrollViewReader { page in
			ScrollView {
				// Not lazy: making each section as it came into view made scrolling stutter.
				VStack(alignment: .leading, spacing: 40) {
					ForEach(sections) { section in
						// Only the header follows the finish, so picking one leaves the other sections alone.
						Group {
							if section.id == "top" {
								DevicePageHeader(
									shown: shown,
									art: art,
									scroll: scroll,
									finish: finish,
									picksFinish: $picksFinish
								)
							} else {
								DevicePageSection(section: section, shown: shown)
							}
						}
						.id(section.id)
					}
				}
				.scrollTargetLayout()
				.padding(.bottom)
			}
			.scrollPosition(id: Binding { scroll.section } set: { scroll.section = $0 }, anchor: .top)
			.detailHeaderScroll(isWhite: shown.imageAsset != nil)
			.overlay(alignment: .trailing) {
				DevicePageRail(scroll: scroll, page: shown.id, sections: sections) { id in
					// Scrolls even when the section is already current but partly scrolled past.
					withAnimation(reduceMotion ? nil : .snappy) {
						page.scrollTo(id, anchor: .top)
						scroll.section = id
					}
				}
			}
			.overlay {
				DevicePageFinishes(
					scroll: scroll,
					isOpen: picksFinish,
					finishes: shown.finishes,
					selectedID: finish?.id,
					choose: chooseFinish,
					close: { picksFinish = false }
				)
			}
			.onScrollPhaseChange { _, phase in
				if phase != .idle { picksFinish = false }
			}
			.haptic(.selection, trigger: finish?.id, on: shown.id)
			.coordinateSpace(name: DeviceView.pageSpace)
			.onChange(of: deviceID) {
				scroll.section = nil
				page.scrollTo("top", anchor: .top)
			}
		}
	}
}

private struct DevicePageSection: View {
	@Environment(\.catalogue) private var catalogue
	let section: DeviceView.Section
	let shown: Device

	var body: some View {
		switch section.id {
			case "whatChanged":
				titled {
					VStack(alignment: .leading, spacing: 14) {
						ForEach(shown.whatChanged.filter(\.isBreakthrough), id: \.self) { change in
							BreakthroughCard(change: change)
						}
						ForEach(shown.whatChanged.filter { !$0.isBreakthrough }, id: \.self) { change in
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
				WallpapersButton(wallpapers: catalogue.wallpapers(for: shown))
					.devicePageColumn(alignment: .leading)
			case "event":
				if let event = catalogue.event(for: shown) {
					LaunchEventCard(event: event)
						.devicePageColumn(alignment: .leading)
				}
			case "model":
				ModelViewerCard(device: shown, variants: catalogue.variants(of: shown))
					.id(shown.id)
					.devicePageColumn(alignment: .leading)
			case "design":
				titled {
					let allRows = catalogue.rows(for: shown)
					let hasDedicatedPortsSection = allRows.contains { $0.property.section == "ports" && !SpecVisibility.isAlwaysHidden($0.property) }
					let sectionRows = allRows.filter { $0.property.section == "design" }
					// iPods have no drawings yet, so their sizes stay in the list.
					let hasDrawing = shown.category != "ipod"
					let hasDims = shown.specs["height"]?.value.number != nil && shown.specs["width"]?.value.number != nil
					let showsDiagramHere = hasDrawing && !hasDedicatedPortsSection && (!shown.buttonItems.isEmpty || !shown.portItems.isEmpty)
					VStack(alignment: .leading, spacing: 18) {
						if hasDims {
							DeviceDimensionsGraphic(device: shown)
						}
						if showsDiagramHere {
							DeviceHardwareDiagram(device: shown)
						}
						let excluded = Set((hasDims ? ["height", "width", "depth", "heightClosed", "widthClosed", "depthClosed", "weight"] : [])
							+ (showsDiagramHere ? ["buttons", "controls"] : []))
						SpecRows(rows: sectionRows.filter { !excluded.contains($0.property.key) })
					}
				}
			case "cameras":
				titled {
					let features = DeviceCameraFeatures(device: shown)
					let excluded = features.shownKeys
					let sectionRows = catalogue.rows(for: shown).filter {
						$0.property.section == "cameras" && !$0.id.hasPrefix("camera.") && !excluded.contains($0.property.key)
					}
					VStack(alignment: .leading, spacing: 18) {
						if !shown.cameras.isEmpty {
							DeviceCameraVisualiser(device: shown)
						}
						features
						SpecRows(rows: sectionRows)
					}
				}
			case "display":
				titled {
					let diagram = DeviceDisplayDiagram(device: shown)
					// The size diagram draws the screen, with its size and cutout.
					let drawsScreen = shown.specs["height"]?.value.number != nil && shown.specs["width"]?.value.number != nil
					// Every Apple Watch is 60 Hz, so it isn't worth a row.
					let excluded = diagram.shownKeys
						.union(drawsScreen ? ["screenSize", "cutout"] : [])
						.union(shown.category == "watch" ? ["refreshRate"] : [])
					VStack(alignment: .leading, spacing: 18) {
						diagram
						SpecRows(rows: catalogue.rows(for: shown).filter { $0.property.section == "display" && !excluded.contains($0.property.key) })
					}
				}
			case "connectivity":
				titled {
					let allRows = catalogue.rows(for: shown)
					let hasDedicatedPortsSection = allRows.contains { $0.property.section == "ports" && !SpecVisibility.isAlwaysHidden($0.property) }
					let hasThunderbolt = (shown.specs["thunderboltPorts"]?.value.number ?? 0) > 0
					let hasNonThunderboltUSB = (shown.specs["usbCPorts"]?.value.number ?? 0) > 0 || (shown.specs["usbAPorts"]?.value.number ?? 0) > 0
					let features = DeviceConnectivityFeatures(device: shown)
					let excludedKeys = features.shownKeys
						.union(!hasDedicatedPortsSection ? [
							"port", "chargingPort", "thunderboltPorts", "thunderboltVersion",
							"usbCPorts", "usbAPorts", "hdmi", "hdmiVersion", "hdmiMax",
							"sdCard", "magSafePort", "headphoneJack", "ethernet",
						] : [])
						.union(hasThunderbolt && !hasNonThunderboltUSB ? ["usbSpeed"] : [])
					let sectionRows = allRows.filter { $0.property.section == "connectivity" && !excludedKeys.contains($0.property.key) }
					VStack(alignment: .leading, spacing: 18) {
						features
						SpecRows(rows: sectionRows)
					}
				}
			case "safety":
				titled {
					let features = DeviceSafetyFeatures(device: shown)
					let sectionRows = catalogue.rows(for: shown).filter {
						$0.property.section == "safety" && !features.shownKeys.contains($0.property.key)
					}
					VStack(alignment: .leading, spacing: 18) {
						features
						SpecRows(rows: sectionRows)
					}
				}
			case "health" where shown.category == "watch":
				titled {
					let features = DeviceSensorFeatures(device: shown)
					let sectionRows = catalogue.rows(for: shown).filter {
						$0.property.section == "health" && !features.shownKeys.contains($0.property.key)
					}
					VStack(alignment: .leading, spacing: 18) {
						features
						SpecRows(rows: sectionRows)
					}
				}
			case "battery":
				titled {
					let diagram = DeviceBatteryDiagram(device: shown)
					let sectionRows = catalogue.rows(for: shown).filter {
						$0.property.section == "battery" && !diagram.shownKeys.contains($0.property.key)
					}
					VStack(alignment: .leading, spacing: 18) {
						diagram
						SpecRows(rows: sectionRows)
					}
				}
			case let id where shown.category == "homepod" && DeviceConnectivityFeatures.homePodSections.contains(id):
				titled {
					let rows = catalogue.rows(for: shown).filter { $0.property.section == id }
					let features = DeviceConnectivityFeatures(homePod: shown, rows: rows)
					VStack(alignment: .leading, spacing: 18) {
						features
						SpecRows(rows: rows.filter { !features.shownKeys.contains($0.property.key) })
					}
				}
			case let id where shown.category == "airpods" && DeviceConnectivityFeatures.airPodsSections.contains(id):
				titled {
					AirPodsFeaturesSection(rows: catalogue.rows(for: shown).filter { $0.property.section == id })
				}
			case "ports":
				titled {
					let allRows = catalogue.rows(for: shown)
					let hasThunderbolt = (shown.specs["thunderboltPorts"]?.value.number ?? 0) > 0
					let hasNonThunderboltUSB = (shown.specs["usbCPorts"]?.value.number ?? 0) > 0 || (shown.specs["usbAPorts"]?.value.number ?? 0) > 0
					let excludedKeys = Set([
						"port", "chargingPort", "thunderboltPorts", "thunderboltVersion",
						"usbCPorts", "usbAPorts", "hdmi", "hdmiVersion", "hdmiMax",
						"sdCard", "magSafePort", "headphoneJack", "ethernet",
					]).union(hasThunderbolt && !hasNonThunderboltUSB ? ["usbSpeed"] : [])
					let sectionRows = allRows.filter { $0.property.section == "ports" }
					VStack(alignment: .leading, spacing: 18) {
						if !shown.portItems.isEmpty {
							DeviceHardwareDiagram(device: shown)
						}
						SpecRows(rows: sectionRows.filter { !excludedKeys.contains($0.property.key) })
					}
				}
			default:
				titled {
					SpecRows(rows: catalogue.rows(for: shown).filter {
						// The header says whether it's supported.
						$0.property.section == section.id && $0.property.key != "appleIntelligence"
					})
				}
		}
	}

	private func titled(@ViewBuilder content: () -> some View) -> some View {
		VStack(alignment: .leading, spacing: 14) {
			Label(section.title, systemImage: section.symbol)
				.font(.title2.bold())
				.accessibilityAddTraits(.isHeader)
			content()
		}
		.devicePageColumn(alignment: .leading)
	}
}

private struct DevicePageHeader: View {
	/// Shown by the status tag's history rather than in the header.
	private static let statusHistoryKeys: Set<String> = ["announced", "released", "discontinued", "serviceStatus", "productAnnounced", "productReleased", "productDiscontinued"]

	@Environment(\.catalogue) private var catalogue
	let shown: Device
	let art: Namespace.ID
	let scroll: DevicePageScroll
	let finish: Finish?
	@Binding var picksFinish: Bool

	var body: some View {
		VStack(spacing: 20) {
			let hasChoice = shown.finishes.count > 1
			// The white is what photos are shot on, so a symbol doesn't get it.
			let isWhite = shown.imageAsset != nil
			DetailHeader(
				isWhite: isWhite,
				hasRail: true,
				title: shown.name,
				bottomChanged: { [scroll] in
					scroll.isWhite = isWhite
					scroll.whiteBottom = $0
				},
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
				VStack(spacing: 16) {
					if let isSupported = shown.supportsAppleIntelligence {
						AppleIntelligenceLabel(isSupported: isSupported)
					}
					StatusHistoryButton(device: shown)
					if let previous = shown.predecessor.flatMap(catalogue.device) {
						RouteLink(route: .device(previous.id)) {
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
				.padding(.top, 8)
			}
			// The status tag opens their history, so these dates and the service status don't repeat here.
			SpecRows(rows: catalogue.rows(for: shown).filter { $0.property.section == "overview" && !Self.statusHistoryKeys.contains($0.property.key) }, filtersByVisibility: false)
				.devicePageColumn(alignment: .center)
		}
	}
}

private struct DevicePageToolbar: ToolbarContent {
	@Environment(\.catalogue) private var catalogue
	@Environment(SavedLibrary.self) private var saved
	let shown: Device
	@Binding var selectedVariantID: String?
	@Binding var owningDevice: Device?
	@Binding var sharingDevice: Device?
	@Binding var picksFinish: Bool

	var body: some ToolbarContent {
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
			ShareMenu(link: .device(shown.id), title: shown.name, help: "Share this device") {
				picksFinish = false
				sharingDevice = shown
			}
		}
	}
}

private extension View {
	func devicePageColumn(alignment: Alignment) -> some View {
		frame(maxWidth: 680, alignment: alignment)
			.padding(.leading, 20)
			.padding(.trailing, 50)
			.frame(maxWidth: .infinity)
	}
}

/// Where the page is scrolled to. It changes with every frame of a scroll, so only the views that follow it read it,
/// and the page's sections are never made again because of it.
@MainActor @Observable final class DevicePageScroll {
	var section: String?
	/// Off when a symbol stands in for the photo, so there's no white for the rail to be over.
	@ObservationIgnored var isWhite = true { didSet { countRailOnWhite() } }
	/// Where the showcase ends, in `DeviceView.pageSpace`.
	var whiteBottom: CGFloat = 400 { didSet { countRailOnWhite() } }
	/// Where the rail's first button starts, in `DeviceView.pageSpace`.
	@ObservationIgnored var railTop: CGFloat = 0 { didSet { countRailOnWhite() } }
	/// How many of the rail's buttons are over the white. It changes far less often than `whiteBottom`, so the rail follows this.
	private(set) var railOnWhite = DevicePageScroll.railButtons(above: 400, from: 0)

	private func countRailOnWhite() {
		let count = isWhite ? Self.railButtons(above: whiteBottom, from: railTop) : 0
		if count != railOnWhite { railOnWhite = count }
	}

	/// The buttons whose middles are above `bottom`, in a rail that starts at `top`.
	private static func railButtons(above bottom: CGFloat, from top: CGFloat) -> Int {
		max(0, Int(((bottom - top) / RailButton.height - 0.5).rounded(.up)))
	}
}

private struct DevicePageRail: View {
	let scroll: DevicePageScroll
	let page: String
	let sections: [DeviceView.Section]
	let jump: (String) -> Void

	var body: some View {
		SectionRail(
			page: page,
			sections: sections,
			current: scroll.section,
			onWhite: scroll.railOnWhite,
			topChanged: { [scroll] in scroll.railTop = $0 },
			jump: jump
		)
	}
}

struct DevicePageFinishes: View {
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
