import SwiftUI

struct ChipsView: View {
	@Environment(\.catalogue) private var catalogue
	var selection: Binding<Route?>? = nil

	var body: some View {
		Group {
			if let selection {
				List(selection: selection) {
					sections(selectable: true)
				}
			} else {
				List {
					sections(selectable: false)
				}
			}
		}
		.scrollContentBackground(.hidden)
		.listStyle(.inset)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.navigationTitle("Chips")
		.toolbarTitleDisplayMode(.inline)
	}

	@ViewBuilder private func sections(selectable: Bool) -> some View {
		ForEach(Part.Kind.chipKinds) { kind in
			let parts = catalogue.parts(kind)
			if !parts.isEmpty {
				Section(kind.title) {
					ForEach(parts) { part in
						let route = Route.part(part.id)
						let row = LabeledContent(part.name) {
							Text(catalogue.devices(using: part).count, format: .number).monospaced()
						}
						if selectable {
							row.tag(route)
						} else {
							NavigationLink(value: route) { row }
						}
					}
				}
			}
		}
	}
}

struct AccessoriesView: View {
	@Environment(\.catalogue) private var catalogue

	var body: some View {
		let kinds = Part.Kind.accessoryKinds.filter {
			Part.Kind.defaultAccessoryKinds.contains($0) || !catalogue.parts($0).isEmpty
		}
		List(kinds) { kind in
			let count = catalogue.parts(kind).count
			NavigationLink {
				AccessoryCategoryView(kind: kind)
			} label: {
				LabeledContent {
					if count > 0 {
						Text(count, format: .number).monospaced()
					}
				} label: {
					Label(kind.title, systemImage: kind.symbol)
				}
			}
		}
		.scrollContentBackground(.hidden)
		.listStyle(.inset)
		.scrollEdgeEffectStyle(.soft, for: .all)
		.navigationTitle("Accessories")
		.toolbarTitleDisplayMode(.inline)
	}
}

struct AccessoryCategoryView: View {
	@Environment(\.catalogue) private var catalogue
	let kind: Part.Kind
	var selection: Binding<Route?>? = nil

	var body: some View {
		let parts = catalogue.parts(kind)
		Group {
			if parts.isEmpty {
				ContentUnavailableView(
					"No \(kind.title) Yet",
					systemImage: kind.symbol,
					description: Text("\(kind.title) will show up here once they're added to the catalogue.")
				)
			} else {
				Group {
					if let selection {
						List(selection: selection) {
							rows(parts, selectable: true)
						}
					} else {
						List {
							rows(parts, selectable: false)
						}
					}
				}
				.scrollContentBackground(.hidden)
				.listStyle(.inset)
				.scrollEdgeEffectStyle(.soft, for: .all)
			}
		}
		.navigationTitle(kind.title)
		.toolbarTitleDisplayMode(.inline)
	}

	@ViewBuilder private func rows(_ parts: [Part], selectable: Bool) -> some View {
		ForEach(parts) { part in
			let route = Route.part(part.id)
			let row = LabeledContent(part.name) {
				Text(catalogue.devices(using: part).count, format: .number).monospaced()
			}
			if selectable {
				row.tag(route)
			} else {
				NavigationLink(value: route) { row }
			}
		}
	}
}

struct PartView: View {
	@Environment(\.catalogue) private var catalogue
	let part: Part

	var body: some View {
		let devices = catalogue.devices(using: part)
		ScrollView {
			VStack(alignment: .leading, spacing: 30) {
				VStack(alignment: .leading, spacing: 12) {
					Label(part.name, systemImage: part.type.symbol)
						.font(.largeTitle.bold())
						.accessibilityAddTraits(.isHeader)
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

				if !part.specs.isEmpty {
					SpecRows(rows: rows(part.specs, prefix: part.id))
				}
				ForEach(part.variants ?? []) { variant in
					VStack(alignment: .leading, spacing: 6) {
						Text("\(variant.name) Version").font(.headline)
						SpecRows(rows: rows(variant.specs, prefix: variant.id))
					}
				}

				if !devices.isEmpty {
					linkList("Used In", devices.map { (nameWithVersion($0), Route.device($0.id)) })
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
			.frame(maxWidth: 680, alignment: .leading)
			.padding(20)
			.frame(maxWidth: .infinity)
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
		.navigationTitle(part.name)
		.toolbarTitleDisplayMode(.inline)
	}

	private func nameWithVersion(_ device: Device) -> String {
		let version = part.variants?.first { $0.id == device.specs["chip"]?.variant }
		return version.map { "\(device.name) (\($0.name))" } ?? device.name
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
				NavigationLink(value: link.route) {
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
