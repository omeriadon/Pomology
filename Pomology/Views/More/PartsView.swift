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
		LabeledContent {
			Text(part.bandCount, format: .number).monospaced()
		} label: {
			HStack(spacing: 10) {
				BandPhoto(asset: part.chart?.bands.lazy.compactMap(\.image).first ?? part.images?.first?.asset)
					.frame(width: 36, height: 36)
				VStack(alignment: .leading, spacing: 2) {
					HStack(spacing: 6) {
						Text(part.name)
						SavedMarks(isOwned: saved.isOwned(part), isBookmarked: saved.isBookmarked(part))
					}
					// Tells apart families that share a name.
					if let sizes = part.chart?.caseSizes {
						Text(sizeText(sizes))
							.font(.caption)
							.foregroundStyle(.secondary)
					}
				}
			}
		}
	}
}

/// The rows for some parts. Tagged for a sidebar selection, or links that push a part's page.
struct PartRows: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(SavedLibrary.self) private var saved
	let parts: [Part]
	let selectable: Bool
	/// Set in My Devices and Bookmarks, where a swipe takes a row off the list.
	var section: CollectionSection?
	/// How many devices use each part, on the right. Chips show it, accessories don't.
	var showsCount = true

	var body: some View {
		ForEach(parts) { part in
			let route = Route.part(part.id)
			let row = Group {
				if part.chart != nil {
					PartFamilyRow(part: part)
				} else {
					let label = HStack(spacing: 10) {
						if Part.Kind.chipKinds.contains(part.type) {
							ChipArtwork(name: part.name, height: 30)
						} else {
							PartArt(part: part)
								.frame(width: 30, height: 30)
						}
						HStack(spacing: 6) {
							Text(part.name)
							SavedMarks(isOwned: saved.isOwned(part), isBookmarked: saved.isBookmarked(part))
						}
					}
					if showsCount {
						LabeledContent {
							Text(catalogue.devices(using: part).count, format: .number).monospaced()
						} label: {
							label
						}
					} else {
						label
					}
				}
			}
			let labelled = VStack(alignment: .leading, spacing: 4) {
				row
				if section == .owned {
					ownedNames(of: part)
				}
			}
			Group {
				if selectable {
					labelled
				} else {
					NavigationLink(value: route) { labelled }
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

	@ViewBuilder private func ownedNames(of part: Part) -> some View {
		let owned = saved.colours(ownedOf: part)
		let names = part.colours.filter { owned.contains($0.id) && $0 != .standard }.map(\.name)
		if !names.isEmpty {
			Text(names.joined(separator: "  ·  "))
				.font(.caption)
				.foregroundStyle(.secondary)
		}
	}
}

/// A part's photo, or a symbol that stands in until there's one.
struct PartArt: View {
	let part: Part

	var body: some View {
		Group {
			if let asset = part.imageAsset {
				Image(asset)
					.resizable()
					.scaledToFit()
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
			.toolbarTitleView("Chips")
	}
}

private struct ChipSectionsList: View {
	@Environment(\.catalogue) private var catalogue
	let selection: Binding<Route?>?

	var body: some View {
		if let selection {
			PromptList(selection: selection) {
				partSections(Part.Kind.chipKinds, in: catalogue, selectable: true)
			}
		} else {
			List {
				partSections(Part.Kind.chipKinds, in: catalogue, selectable: false)
			}
		}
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
		.toolbarTitleView(kind.title)
		.toolbar {
			if kind.sidebarKind == .keyboard {
				ToolbarItem(placement: .primaryAction) {
					InputFilterMenu(inputs: $inputs)
				}
			}
		}
	}

	private func rows(_ sections: [PartSection], selectable: Bool) -> some View {
		ForEach(sections) { section in
			Section(section.title) {
				PartRows(parts: section.parts, selectable: selectable, showsCount: false)
			}
		}
	}
}

/// Picks which kinds of input device the list shows.
private struct InputFilterMenu: View {
	@Binding var inputs: Set<Part.InputKind>

	var body: some View {
		Menu {
			Section("Kind") {
				ForEach(Part.InputKind.allCases) { input in
					Toggle(input.title, isOn: membership(of: input))
				}
			}
			if !inputs.isEmpty {
				Divider()
				Button("Clear Filters", systemImage: "xmark", role: .destructive) { inputs = [] }
			}
		} label: {
			Label("Filter", systemImage: inputs.isEmpty ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill")
		}
		#if os(iOS)
		.menuActionDismissBehavior(.disabled)
		#endif
	}

	private func membership(of input: Part.InputKind) -> Binding<Bool> {
		Binding {
			inputs.contains(input)
		} set: { isOn in
			if isOn { inputs.insert(input) } else { inputs.remove(input) }
		}
	}
}

struct PartView: View {
	@Environment(\.catalogue) private var catalogue
	let part: Part

	var body: some View {
		let usedEntries = catalogue.devices(using: part)
		ScrollView {
			VStack(alignment: .leading, spacing: 30) {
				if let chart = part.chart {
					BandFamilyView(part: part, chart: chart)
						.id(part.id)
				} else {
					VStack(alignment: .leading, spacing: 12) {
						if Part.Kind.chipKinds.contains(part.type) {
							ChipArtwork(name: part.name, height: 150)
								.padding(.bottom, 10)
							Text(part.name)
								.font(.largeTitle.bold())
								.accessibilityAddTraits(.isHeader)
						} else {
							Label { Text(part.name) } icon: { part.type.icon }
								.font(.largeTitle.bold())
								.accessibilityAddTraits(.isHeader)
						}
						Text(part.summary)
							.fontDesign(.serif)
							.lineSpacing(4)
						if let finishes = part.finishes {
							let names = finishes.map(\.name)
							Text(names.joined(separator: "  ·  "))
								.font(.subheadline)
								.foregroundStyle(.secondary)
								.accessibilityLabel("Colours: \(names.formatted())")
						}
					}

					if let images = part.images, !images.isEmpty {
						LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 14)], spacing: 14) {
							ForEach(images) { image in
								VStack(spacing: 6) {
									if let asset = image.asset {
										Image(asset)
											.resizable()
											.scaledToFit()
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

				if !part.specs.isEmpty {
					SpecRows(rows: rows(part.specs, prefix: part.id))
				}
				ForEach(part.variants ?? []) { variant in
					VStack(alignment: .leading, spacing: 6) {
						Text("\(variant.name) Version").font(.headline)
						SpecRows(rows: rows(variant.specs, prefix: variant.id))
					}
				}

				if !usedEntries.isEmpty {
					linkList("Used In", usedInLinks(for: usedEntries))
				}
				if let previous = part.predecessor.flatMap({ catalogue.parts[$0] }) {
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
			// Band families are a grid of photos, which suits a wider column.
			.frame(maxWidth: part.chart == nil ? 680 : 960, alignment: .leading)
			.padding(20)
			.frame(maxWidth: .infinity)
		}
		.returnsToTop(for: part.id)
		.toolbarTitleView(part.name)
		.toolbar {
			if part.isAccessory {
				ToolbarItemGroup(placement: .primaryAction) {
					OwnActions(item: part)
					BookmarkButton(item: part)
				}
			}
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
