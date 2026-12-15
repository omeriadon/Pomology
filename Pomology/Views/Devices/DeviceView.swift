import Defaults
import SwiftData
import SwiftUI

struct DeviceView: View {
	struct Section: Identifiable, Hashable {
		let id: String
		let title: String
		let symbol: String
	}

	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(\.catalogue) private var catalogue
	@Environment(\.modelContext) private var context
	@Environment(Browser.self) private var browser
	@Environment(\.screenScope) private var scope
	@Namespace private var art
	@Query private var saved: [SavedDevice]
	@Default(.showsRail) private var showsRail
	@Default(.showsWikipedia) private var showsWikipedia
	@State private var currentSection: String?
	@State private var owningDevice: Device?
	@State private var selectedID: String
	let device: Device

	init(device: Device) {
		self.device = device
		_selectedID = State(initialValue: device.id)
	}

	private var group: DeviceGroup? { catalogue.group(device.id) }
	private var active: Device { group?.variant(id: selectedID) ?? device }
	private var pageKey: String { "\(scope)/device.\(device.id)" }

	var body: some View {
		let sections = visibleSections
		ScrollViewReader { page in
			HStack(spacing: 0) {
				ScrollView {
					VStack(alignment: .leading, spacing: 34) {
						ForEach(sections) { section in
							content(for: section)
								.id(section.id)
						}
					}
					.scrollTargetLayout()
					.frame(maxWidth: 680)
					.padding(.leading, 20)
					.padding(.trailing, showsRail ? 6 : 20)
					.padding(.vertical)
					.frame(maxWidth: .infinity)
				}
				.scrollPosition(id: $currentSection, anchor: .top)
				.scrollEdgeEffectStyle(.soft, for: .all)
				.keepsScrollPosition("device.\(device.id)")

				if showsRail {
					SectionRail(sections: sections, current: currentSection) { id in
						// Scrolls even when the section is already current but partly scrolled past.
						withAnimation(reduceMotion ? nil : .snappy) {
							page.scrollTo(id, anchor: .top)
							currentSection = id
						}
					}
				}
			}
		}
		.toolbarTitleView(group?.name ?? active.name)
		.toolbar { actions }
		.haptic(.selection, trigger: selectedID)
		.sheet(item: $owningDevice) { device in
			NavigationStack { OwnDeviceView(device: device, namespace: art) }
		}
		.onChange(of: device.id) { _, newValue in
			selectedID = newValue
		}
		.onAppear {
			if let size = browser.pageSizes[pageKey], group?.variant(id: size) != nil {
				selectedID = size
			}
			if let sheet = browser.openSheet, sheet.page == pageKey {
				owningDevice = catalogue.device(sheet.item)
			}
		}
		.onChange(of: selectedID) { _, newValue in
			browser.pageSizes[pageKey] = newValue == device.id ? nil : newValue
		}
		.onChange(of: owningDevice?.id) { _, newValue in
			browser.setSheet(newValue, on: pageKey)
		}
	}

	// MARK: Sections

	private var visibleSections: [Section] {
		var result = [Section(id: "top", title: active.name, symbol: active.symbol)]
		if !active.whatChanged.isEmpty {
			result.append(Section(id: "whatChanged", title: active.predecessor == nil ? "What's New" : "What Changed", symbol: "wand.and.sparkles"))
		}
		let rows = catalogue.rows(for: active)
		for section in catalogue.sections where section.id != "overview" && section.id != "more" {
			if rows.contains(where: { $0.property.section == section.id }) {
				result.append(Section(id: section.id, title: section.title, symbol: section.symbol))
			}
		}
		if active.notes != nil || (showsWikipedia && active.wikipedia != nil) {
			result.append(Section(id: "about", title: "About", symbol: "text.book.closed"))
		}
		if let more = catalogue.sections.first(where: { $0.id == "more" }) {
			result.append(Section(id: more.id, title: more.title, symbol: more.symbol))
		}
		return result
	}

	@ViewBuilder private func content(for section: Section) -> some View {
		switch section.id {
			case "top":
				header
			case "whatChanged":
				titled(section) {
					VStack(alignment: .leading, spacing: 14) {
						ForEach(active.whatChanged, id: \.self) { change in
							Label {
								Text(change.text)
							} icon: {
								Image(systemName: change.symbol).foregroundStyle(.tint)
							}
						}
					}
					.labelReservedIconWidth(26)
				}
			case "about":
				titled(section) { about }
			default:
				titled(section) {
					SpecRows(rows: catalogue.rows(for: active).filter { $0.property.section == section.id })
				}
		}
	}

	private func titled(_ section: Section, @ViewBuilder content: () -> some View) -> some View {
		VStack(alignment: .leading, spacing: 14) {
			Label(section.title, systemImage: section.symbol)
				.font(.title2.bold())
				.accessibilityAddTraits(.isHeader)
			content()
		}
	}

	private var header: some View {
		VStack(spacing: 20) {
			DevicePhoto(device: active, finish: active.finishes.first)
				.frame(width: 190, height: 190)
				.deviceArtSource("art-\(active.id)", in: art)
				.padding(.top, 12)
			VStack(spacing: 6) {
				Text(active.name)
					.font(.largeTitle.bold())
					.accessibilityAddTraits(.isHeader)
				if let previous = active.predecessor.flatMap(catalogue.device) {
					RouteLink(route: .device(previous.id)) {
						Text("Replaced \(catalogue.group(previous.id)?.name ?? previous.name)").font(.subheadline)
					}
				}
			}
			if let group, group.hasMultipleSizes {
				Picker("Size", selection: $selectedID) {
					ForEach(group.variants) { variant in
						Text(variant.sizeLabel ?? variant.name).tag(variant.id)
					}
				}
				.pickerStyle(.segmented)
				.labelsHidden()
				.frame(maxWidth: 320)
			}
			FlowingNames(names: active.finishes.map(\.name))
			SpecRows(rows: catalogue.rows(for: active).filter { $0.property.section == "overview" })
		}
		.frame(maxWidth: .infinity)
	}

	private var about: some View {
		VStack(alignment: .leading, spacing: 16) {
			if let notes = active.notes {
				Text(notes).fontDesign(.serif)
			}
			if showsWikipedia, let wikipedia = active.wikipedia {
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

	@ToolbarContentBuilder private var actions: some ToolbarContent {
		let currentDeviceID = catalogue.currentDevice?.id
		let isCurrent = active.id == currentDeviceID
		let isBookmarked = group.map { saved.isBookmarked($0) } ?? saved.isOn(\.isBookmarked, for: active)
		let isOwned = saved.isOwned(active, currentDeviceID: currentDeviceID)
		let isCompared = browser.isCompared(active)
		ToolbarItemGroup(placement: .primaryAction) {
			if isCurrent {
				Button("This Device", systemImage: "checkmark.seal.fill") {}
					.disabled(true)
					.help("This is your current device")
			} else if isOwned {
				Button("I Don't Own This", systemImage: "checkmark.seal.fill") {
					saved.toggleOwned(for: active, currentDeviceID: currentDeviceID, in: context)
				}
				.haptic(.success, trigger: isOwned)
			} else {
				Button("I Own This", systemImage: "checkmark.seal") {
					// One finish needs no choice, so nothing to ask.
					if active.finishes.count <= 1 {
						saved.toggleOwned(for: active, currentDeviceID: currentDeviceID, in: context)
					} else {
						owningDevice = active
					}
				}
			}
			Button(isCompared ? "Remove from Compare" : "Add to Compare", systemImage: isCompared ? "square.split.2x1.fill" : "square.split.2x1") {
				browser.toggleCompared(active)
			}
			.disabled(!isCompared && !browser.canCompareMore(for: active))
			.haptic(.selection, trigger: isCompared)
			Button(isBookmarked ? "Remove Bookmark" : "Bookmark", systemImage: isBookmarked ? "bookmark.fill" : "bookmark") {
				if let group {
					saved.toggleBookmark(for: group, in: context)
				} else {
					saved.toggle(\.isBookmarked, for: active, in: context)
				}
			}
			.haptic(.success, trigger: isBookmarked)
		}
	}
}

/// Finish names for now. The textured swatches will go here.
private struct FlowingNames: View {
	let names: [String]

	var body: some View {
		Text(names.joined(separator: "  ·  "))
			.font(.subheadline)
			.foregroundStyle(.secondary)
			.multilineTextAlignment(.center)
			.accessibilityLabel("Finishes: \(names.formatted())")
	}
}
