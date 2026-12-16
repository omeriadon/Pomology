import Defaults
import SwiftUI

struct DeviceView: View {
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
	@State private var currentSection: String?
	@State private var owningDevice: Device?
	let device: Device

	private var pageKey: String { "\(scope)/device.\(device.id)" }

	var body: some View {
		let sections = visibleSections
		ScrollViewReader { page in
			HStack(spacing: 0) {
				ScrollView {
					// Sections are only made as they come into view. Making a whole page up front is what held up each click.
					LazyVStack(alignment: .leading, spacing: 34) {
						ForEach(sections) { section in
							content(for: section)
								.id(section.id)
						}
					}
					.scrollTargetLayout()
					.frame(maxWidth: 680)
					.padding(.leading, 20)
					.padding(.trailing, showsRail ? 6 : 20)
					.padding(.bottom)
					.frame(maxWidth: .infinity)
				}
				.scrollPosition(id: $currentSection, anchor: .top)
				.scrollEdgeEffectStyle(.soft, for: .all)

				if showsRail {
					SectionRail(page: device.id, sections: sections, current: currentSection) { id in
						// Scrolls even when the section is already current but partly scrolled past.
						withAnimation(reduceMotion ? nil : .snappy) {
							page.scrollTo(id, anchor: .top)
							currentSection = id
						}
					}
				}
			}
			// The page stays and takes on the next device, which is much quicker than making another.
			.onChange(of: device.id) {
				owningDevice = nil
				currentSection = nil
				page.scrollTo("top", anchor: .top)
			}
		}
		.toolbarTitleView(device.name)
		.toolbar { actions }
		.sheet(item: $owningDevice) { device in
			NavigationStack { OwnDeviceView(device: device, namespace: art) }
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

	private var visibleSections: [Section] {
		var result = [Section(id: "top", title: device.name, symbol: device.symbol)]
		if !device.whatChanged.isEmpty {
			result.append(Section(id: "whatChanged", title: device.predecessor == nil ? "What's New" : "What Changed", symbol: "wand.and.sparkles"))
		}
		let rows = catalogue.rows(for: device)
		for section in catalogue.sections where section.id != "overview" && section.id != "more" {
			if rows.contains(where: { $0.property.section == section.id }) {
				result.append(Section(id: section.id, title: section.title, symbol: section.symbol))
			}
		}
		if device.notes != nil || (showsWikipedia && device.wikipedia != nil) {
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
						ForEach(device.whatChanged, id: \.self) { change in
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
					SpecRows(rows: catalogue.rows(for: device).filter { $0.property.section == section.id })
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
			DevicePhoto(device: device, finish: device.finishes.first)
				.frame(width: 190, height: 190)
				.deviceArtSource("art-\(device.id)", in: art)
				// All the space above the photo is here, so scrolling to this section goes right to the top.
				.padding(.top, 28)
			VStack(spacing: 6) {
				Text(device.name)
					.font(.largeTitle.bold())
					.accessibilityAddTraits(.isHeader)
				if let previous = device.predecessor.flatMap(catalogue.device) {
					RouteLink(route: .device(previous.id)) {
						Text("Replaced \(previous.name)").font(.subheadline)
					}
				}
			}
			FlowingNames(names: device.finishes.map(\.name))
			SpecRows(rows: catalogue.rows(for: device).filter { $0.property.section == "overview" })
		}
		.frame(maxWidth: .infinity)
	}

	private var about: some View {
		VStack(alignment: .leading, spacing: 16) {
			if let notes = device.notes {
				Text(notes).fontDesign(.serif)
			}
			if showsWikipedia, let wikipedia = device.wikipedia {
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
		let isCurrent = device.id == currentDeviceID
		let isBookmarked = saved.isBookmarked(device)
		let isOwned = saved.isOwned(device, currentDeviceID: currentDeviceID)
		let isCompared = browser.isCompared(device)
		ToolbarItemGroup(placement: .primaryAction) {
			if isCurrent {
				// Already yours. Tapping only asks which colour, when there's more than one.
				Button("This Device", systemImage: "checkmark.seal.fill") { owningDevice = device }
					.disabled(device.colours.count == 1)
					.help("This is your current device")
			} else if isOwned {
				Button("I Don't Own This", systemImage: "checkmark.seal.fill") {
					saved.disown(device)
				}
				.haptic(.success, trigger: isOwned, on: device.id)
			} else {
				Button("I Own This", systemImage: "checkmark.seal") {
					// One colour needs no choice, so nothing to ask.
					if device.colours.count == 1 {
						saved.own(device, in: device.colours[0])
					} else {
						owningDevice = device
					}
				}
			}
			Button(isCompared ? "Remove from Compare" : "Add to Compare", systemImage: isCompared ? "square.split.2x1.fill" : "square.split.2x1") {
				browser.toggleCompared(device)
			}
			.disabled(!isCompared && !browser.canCompareMore(for: device))
			.haptic(.selection, trigger: isCompared, on: device.id)
			Button(isBookmarked ? "Remove Bookmark" : "Bookmark", systemImage: isBookmarked ? "bookmark.fill" : "bookmark") {
				saved.toggleBookmark(for: device)
			}
			.haptic(.success, trigger: isBookmarked, on: device.id)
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
