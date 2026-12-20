import SwiftUI

/// One section per kind of part, headed by its title, with the parts underneath. Kinds with no parts are left out.
func partSections(_ kinds: [Part.Kind], in catalogue: Catalogue, selectable: Bool) -> some View {
	ForEach(kinds) { kind in
		let parts = catalogue.parts(kind)
		if !parts.isEmpty {
			Section(kind.title) {
				PartRows(parts: parts, selectable: selectable)
			}
		}
	}
}

/// A row in the list of band families.
struct PartFamilyRow: View {
	@Environment(SavedLibrary.self) private var saved
	let part: Part

	var body: some View {
		CatalogueRow(title: part.name, isOwned: saved.isOwned(part)) { _ in
			BandPhoto(asset: part.chart?.bands.lazy.compactMap(\.image).first ?? part.images?.first?.asset)
		}
	}
}

/// The rows for some parts. Tagged for a sidebar selection, or links that push a part's page.
struct PartRows: View {
	@Environment(SavedLibrary.self) private var saved
	let parts: [Part]
	let selectable: Bool
	/// Set in My Devices and Bookmarks, where a swipe takes a row off the list.
	var section: CollectionSection?

	var body: some View {
		ForEach(parts) { part in
			let route = Route.part(part.id)
			let row = Group {
				if part.chart != nil {
					PartFamilyRow(part: part)
				} else {
					CatalogueRow(
						title: part.name,
						isOwned: section != .owned && saved.isOwned(part),
						isBookmarked: section != .bookmarks && saved.isBookmarked(part)
					) { side in
						if Part.Kind.chipKinds.contains(part.type) {
							ChipArtwork(name: part.name, fitting: side)
						} else {
							PartArt(part: part)
						}
					}
				}
			}
			Group {
				if selectable {
					row
						.listRowInsets(.catalogueRow)
				} else {
					RouteLink(route: route) { row }
				}
			}
			.swipeActions(edge: .trailing) {
				switch section {
					case .owned?:
						Button("I Don't Own This", systemImage: "checkmark.seal") { saved.disown(part) }
							.tint(.red)
					case .bookmarks?:
						Button("Remove Bookmark", systemImage: "bookmark.slash") { saved.toggleBookmark(for: part) }
							.tint(.orange)
					case nil:
						EmptyView()
				}
			}
			.accessoryMenu(part)
			.pickable(route, enabled: selectable)
		}
	}
}

/// A part's photo, or a symbol that stands in until there's one.
struct PartArt: View {
	let part: Part

	var body: some View {
		Group {
			if let asset = part.imageAsset {
				CatalogueImage(asset)
			} else {
				part.type.image
					.resizable()
					.scaledToFit()
					.foregroundStyle(.secondary)
			}
		}
		.accessibilityHidden(true)
	}
}

/// The chips, one section each. The chips column in a wide window, and the Chips tab in a narrow one.
struct ChipsView: View {
	var selection: Binding<Route?>?

	var body: some View {
		ChipSectionsList(selection: selection)
			.scrollContentBackground(.hidden)
			.listStyle(.inset)
			.requiresCatalogue(["components"], title: "Chips and Components")
			.toolbarTitleView("Chips")
			.shareLinkToolbar(.chips, title: "Chips")
			.toolbar {
				ToolbarItem(placement: .primaryAction) {
					ChipFilterMenu()
				}
			}
	}
}

private struct ChipSectionsList: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	let selection: Binding<Route?>?

	var body: some View {
		let kinds = browser.visibleChipKinds
		if let selection {
			PromptList(selection: selection) {
				partSections(kinds, in: catalogue, selectable: true)
			}
		} else {
			List {
				partSections(kinds, in: catalogue, selectable: false)
			}
		}
	}
}

/// Picks which classes of chip the Chips list shows. Only classes the catalogue has are offered.
private struct ChipFilterMenu: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser

	var body: some View {
		@Bindable var browser = browser
		KindFilterMenu(
			heading: "Kind",
			kinds: Part.Kind.chipKinds.filter { !catalogue.parts($0).isEmpty },
			title: \.title,
			selection: $browser.chipKinds
		)
	}
}

struct AccessoryCategoryView: View {
	@Environment(\.catalogue) private var catalogue
	let kind: Part.Kind
	var selection: Binding<Route?>?
	/// The kinds of input device to show. Empty shows them all.
	@State private var inputs: Set<Part.InputKind> = []

	var body: some View {
		let sections = catalogue.partSections(for: kind, inputs: inputs)
		let parts = sections.flatMap(\.parts)
		Group {
			if parts.isEmpty {
				ContentUnavailableView {
					Label { Text("No \(kind.title) Yet") } icon: { kind.icon }
				} description: {
					Text("\(kind.title) will show up here once they're added to the catalogue.")
				}
			} else if kind == .band {
				BandListView(parts: parts, selection: selection)
			} else {
				Group {
					if let selection {
						PromptList(selection: selection) {
							rows(sections, selectable: true)
						}
					} else {
						List {
							rows(sections, selectable: false)
						}
					}
				}
				.scrollContentBackground(.hidden)
				.listStyle(.inset)
				.headersScroll()
				.scrollEdgeEffectStyle(.soft, for: .all)
			}
		}
		.requiresCatalogue([kind == .band ? "bands" : "accessories"], title: kind.title)
		.toolbarTitleView(kind.title)
		.shareLinkToolbar(.kind(kind), title: kind.title)
		.toolbar {
			if kind.sidebarKind == .keyboard {
				ToolbarItem(placement: .primaryAction) {
					KindFilterMenu(heading: "Kind", kinds: Part.InputKind.allCases, title: \.title, selection: $inputs)
				}
			}
		}
	}

	private func rows(_ sections: [PartSection], selectable: Bool) -> some View {
		ForEach(sections) { section in
			Section(section.title) {
				PartRows(parts: section.parts, selectable: selectable)
			}
		}
	}
}

struct PartView: View {
	@Environment(\.catalogue) private var catalogue
	let part: Part

	var body: some View {
		Group {
			if let chart = part.chart {
				// Band families are their own design: a heading, then a grid of photos in a wider column.
				ScrollView {
					VStack(alignment: .leading, spacing: 30) {
						BandFamilyView(part: part, chart: chart)
							.id(part.id)
						details
					}
					.frame(maxWidth: 960, alignment: .leading)
					.padding(20)
					.frame(maxWidth: .infinity)
				}
				.returnsToTop(for: part.id)
				.toolbarTitleView(part.name)
			} else {
				ScrollView {
					VStack(spacing: 30) {
						header
						VStack(alignment: .leading, spacing: 30) {
							Text(part.summary)
								.fontDesign(.serif)
								.lineSpacing(4)
							let _ = CatalogueStore.shared.state?.modelIndex
							ModelViewerCard(part: part)
							gallery
							details
						}
						.frame(maxWidth: 680, alignment: .leading)
						.padding(.horizontal, 20)
						.frame(maxWidth: .infinity)
					}
					.padding(.bottom, 20)
				}
				.detailHeaderScroll()
				.returnsToTop(for: part.id)
			}
		}
		.toolbar {
			if part.isAccessory, part.type != .band {
				ToolbarItemGroup(placement: .primaryAction) {
					OwnActions(item: part)
					BookmarkButton(item: part)
				}
			}
		}
		.shareLinkToolbar(.part(part.id), title: part.name)
	}

	private var header: some View {
		DetailHeader(title: part.name, finishes: part.finishes?.map(\.name) ?? []) {
			if Part.Kind.chipKinds.contains(part.type) {
				ChipArtwork(name: part.name, height: 150)
			} else {
				PartArt(part: part)
					// A symbol standing in for a photo would be huge at full size.
					.padding(part.imageAsset == nil ? 80 : 0)
			}
		} subtitle: {
			if let previous {
				RouteLink(route: .part(previous.id)) {
					Text("Replaced \(previous.name)")
				}
			}
		}
	}

	private var previous: Part? {
		part.predecessor.flatMap { catalogue.parts[$0] }
	}

	/// Every photo, when there's more than the one the header shows.
	@ViewBuilder private var gallery: some View {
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

	/// What follows the top of the page: specs, then links to everything related.
	@ViewBuilder private var details: some View {
		let usedEntries = catalogue.devices(using: part)
		if !part.specs.isEmpty {
			SpecRows(rows: rows(part.specs, prefix: part.id), collapsesAdvanced: true)
		}
		ForEach(part.variants ?? []) { variant in
			VStack(alignment: .leading, spacing: 6) {
				Text("\(variant.name) Version").font(.headline)
				SpecRows(rows: rows(variant.specs, prefix: variant.id), collapsesAdvanced: true)
			}
		}

		if part.type == .chip {
			ChipPerformanceSection(part: part)
		}
		if !usedEntries.isEmpty {
			linkList("Used In", usedInLinks(for: usedEntries))
		}
		// A band family has no header link, so it lists what it replaced here.
		if part.chart != nil, let previous {
			linkList("Replaced", [(previous.name, .part(previous.id))])
		}
		let successors = catalogue.parts.values.filter { $0.predecessor == part.id }.sorted { $0.name < $1.name }
		if !successors.isEmpty {
			linkList("Replaced By", successors.map { ($0.name, .part($0.id)) })
		}
		if !siblings.isEmpty {
			linkList("Same Generation", siblings.map { ($0.name, .part($0.id)) })
		}
	}

	private func usedInLinks(for devices: [Device]) -> [(name: String, route: Route)] {
		devices.map { device in
			let label = versionName(for: device).map { "\(device.name) (\($0))" } ?? device.name
			return (label, .device(device.id))
		}
	}

	private func versionName(for device: Device) -> String? {
		part.variants?.first { $0.id == device.specs["chip"]?.variant }?.name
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
				SpecRow(id: "\(prefix).\(property.key)", label: property.label, group: nil, property: property, spec: spec, source: spec.evidence?.first.flatMap { part.sources[$0.source] })
			}
		}
	}

	private func linkList(_ title: String, _ links: [(name: String, route: Route)]) -> some View {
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
