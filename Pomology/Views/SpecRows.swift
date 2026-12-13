import SwiftUI

/// Label and value rows, split up when a device has more than one screen.
struct SpecRows: View {
	let rows: [SpecRow]

	var body: some View {
		let groups = rows.reduce(into: [String?]()) { if !$0.contains($1.group) { $0.append($1.group) } }
		VStack(alignment: .leading, spacing: 18) {
			ForEach(groups, id: \.self) { group in
				VStack(alignment: .leading, spacing: 0) {
					if let group {
						Text(group).font(.headline).padding(.bottom, 4)
					}
					let groupRows = rows.filter { $0.group == group }
					ForEach(groupRows) { row in
						SpecRowView(row: row)
						if row != groupRows.last { Divider() }
					}
				}
			}
		}
	}
}

struct SpecRowView: View {
	@Environment(\.catalogue) private var catalogue
	@AppStorage(Setting.units) private var units = UnitSystem.metric
	let row: SpecRow

	var body: some View {
		HStack(alignment: .firstTextBaseline, spacing: 16) {
			Text(row.label).foregroundStyle(.secondary)
			Spacer(minLength: 0)
			value.multilineTextAlignment(.trailing)
		}
		.padding(.vertical, 9)
		.accessibilityElement(children: links.isEmpty ? .combine : .contain)
		.contextMenu {
			if let source = row.source {
				Link(destination: source.url) { Label("Open Source", systemImage: "safari") }
			}
		}
	}

	/// The pages this value leads to: parts, or an operating system.
	private var links: [(name: String, route: Route)] {
		if ["launchOS", "latestOS"].contains(row.property.key), let text = row.value.string, let system = catalogue.system(named: text) {
			return [(text, .system(system.id))]
		}
		guard row.property.type == .link || row.property.type == .links else { return [] }
		return row.value.strings.compactMap { catalogue.parts[$0] }.map { ($0.name, .part($0.id)) }
	}

	@ViewBuilder private var value: some View {
		if links.isEmpty {
			SpecFormatter(units: units, catalogue: catalogue).text(row)
				.foregroundStyle(row.isKnown ? .primary : .tertiary)
				.textSelection(.enabled)
				// Selectable text on Mac cuts off with "…" instead of wrapping without this.
				.fixedSize(horizontal: false, vertical: true)
				.accessibilityLabel(row.isKnown ? SpecFormatter(units: units, catalogue: catalogue).plain(row) : "Unknown")
		} else {
			VStack(alignment: .trailing, spacing: 6) {
				ForEach(links, id: \.route) { link in
					NavigationLink(value: link.route) {
						HStack(spacing: 4) {
							Text(link.name)
								.fontDesign(row.property.type == .text ? .monospaced : .default)
							Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(.tertiary)
						}
					}
					.buttonStyle(.plain)
				}
			}
		}
	}
}
