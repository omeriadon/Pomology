import Defaults
import SwiftUI

/// Label and value rows, split up when a device has more than one screen.
struct SpecRows: View {
	/// Read once here, not by every row.
	@Default(.units) private var units
	@SpecVisibilitySetting private var specVisibility
	let rows: [SpecRow]
	/// Leaves out advanced specs unless they're turned on.
	var filtersByVisibility = true
	/// Shows the advanced specs when there are no simple ones.
	var fallsBackWhenAllHidden = false
	/// Shows every row, including dates and advanced specs, on a page that says everything in its rows.
	var showsEverything = false
	/// Off where the page has already named the group above.
	var showsGroupNames = true

	private var shownRows: [SpecRow] {
		if showsEverything { return rows }
		let eligible = rows.filter { !SpecVisibility.isAlwaysHidden($0.property) }
		guard filtersByVisibility else { return eligible }
		let preferred = eligible.filter { specVisibility.isVisible($0.property) }
		if !preferred.isEmpty || !fallsBackWhenAllHidden {
			return preferred
		}
		// Parts pages often have only advanced specs, so show those rather than opening empty.
		return eligible
	}

	var body: some View {
		let shown = shownRows
		let groups = shown.reduce(into: [String?]()) { if !$0.contains($1.group) { $0.append($1.group) } }
		if !shown.isEmpty {
			VStack(alignment: .leading, spacing: 18) {
				ForEach(groups, id: \.self) { group in
					VStack(alignment: .leading, spacing: 0) {
						if showsGroupNames, let group {
							Text(group).font(.headline).padding(.bottom, 4)
						}
						let everyRow = shown.filter { $0.group == group }
						let linksMemory = everyRow.contains { $0.spec?.byStorage != nil }
						// The memory row already gives the storage sizes when the two are linked.
						let groupRows = linksMemory ? everyRow.filter { !MemoryStorageRow.absorbedKeys.contains($0.property.key) } : everyRow
						// Benchmark scores share one place, where the first of them would be. It has every version, even when advanced specs are hidden.
						let firstBenchmark = groupRows.first { Benchmark.includes($0.property) }
						let listedRows = groupRows.filter { !Benchmark.includes($0.property) || $0.id == firstBenchmark?.id }
						ForEach(listedRows) { row in
							if Benchmark.includes(row.property) {
								BenchmarkRows(rows: rows.filter { $0.group == group && Benchmark.includes($0.property) }, units: units)
							} else if let sizes = row.spec?.byStorage {
								MemoryStorageRow(row: row, groups: sizes)
							} else {
								SpecRowView(row: row, units: units)
							}
							if row.id != listedRows.last?.id { Divider() }
						}
					}
				}
			}
		}
	}
}

struct SpecRowView: View {
	@Environment(\.catalogue) private var catalogue
	let row: SpecRow
	let units: UnitSystem

	var body: some View {
		HStack(alignment: .firstTextBaseline, spacing: 16) {
			rowLabel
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

	@ViewBuilder private var rowLabel: some View {
		switch row.property.key {
			case "spatialVideo":
				Label(row.label, systemImage: "spatial.capture")
					.foregroundStyle(.secondary)
			case "satellite":
				Label { Text(row.label) } icon: { Image("satellite").imageScale(.small) }
					.foregroundStyle(.secondary)
			case "wirelessCharging":
				let hasMagSafe = magSafeSpeed != nil
				Label { Text(hasMagSafe ? "MagSafe" : row.label) } icon: { Image(hasMagSafe ? "magsafe.charger" : "wirelesscharging").imageScale(.small) }
					.foregroundStyle(.secondary)
			case "chargingCaseQi":
				Label { Text(row.label) } icon: { Image("wirelesscharging").imageScale(.small) }
					.foregroundStyle(.secondary)
			case "chargingCaseMagSafe":
				Label { Text(row.label) } icon: { Image("magsafe.charger").imageScale(.small) }
					.foregroundStyle(.secondary)
			case "bluetooth", "airtagBluetooth":
				Label { Text(row.label) } icon: { Image(custom: "bluetooth").imageScale(.small) }
					.foregroundStyle(.secondary)
			case "airtagNFC":
				Label { Text(row.label) } icon: { Image(custom: "nfc.app").imageScale(.small) }
					.foregroundStyle(.secondary)
			default:
				Text(row.label).foregroundStyle(.secondary)
		}
	}

	/// The wattage on an iPhone with MagSafe, whose row is named MagSafe and so only needs this as its value.
	private var magSafeSpeed: Double? {
		guard row.property.key == "wirelessCharging", let charging = WirelessCharging(row.value), charging.standard.hasMagSafe else { return nil }
		return charging.speed
	}

	/// The pages this value leads to: parts, or an operating system.
	private var links: [(name: String, route: Route, chip: String?)] {
		if ["launchOS", "latestOS"].contains(row.property.key), let text = row.value.string, let system = catalogue.system(named: text) {
			return [(text, .system(system.id), nil)]
		}
		guard row.property.type == .link || row.property.type == .links else { return [] }
		let variantID = row.spec?.variant
		return row.value.strings.enumerated().compactMap { index, id in
			guard let part = catalogue.parts[id] else { return nil }
			let chip = Part.Kind.chipKinds.contains(part.type) ? part.name : nil
			if index == 0, let variantID, let variant = part.variants?.first(where: { $0.id == variantID }) {
				return ("\(part.name) (\(variant.name))", .part(part.id), chip)
			}
			return (part.name, .part(part.id), chip)
		}
	}

	@ViewBuilder private var value: some View {
		if let magSafeSpeed {
			Text("\(Text(verbatim: magSafeSpeed.formatted()).fontDesign(.monospaced))\u{00A0}W")
				.modifier(SelectableOnReach())
		} else if links.isEmpty {
			SpecFormatter(units: units, catalogue: catalogue).text(row)
				.foregroundStyle(row.isKnown ? .primary : .tertiary)
				.modifier(SelectableOnReach())
				// Selectable text on Mac cuts off with "…" instead of wrapping without this.
				.fixedSize(horizontal: false, vertical: true)
				.accessibilityLabel(row.isKnown ? SpecFormatter(units: units, catalogue: catalogue).plain(row) : "Unknown")
		} else {
			VStack(alignment: .trailing, spacing: 6) {
				ForEach(links, id: \.route) { link in
					RouteLink(route: link.route) {
						HStack(spacing: link.chip == nil ? 4 : 8) {
							if let chip = link.chip {
								ChipBadge(name: chip)
							}
							Text(link.name)
							Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(.tertiary)
						}
					}
					.buttonStyle(.plain)
				}
			}
		}
	}
}

/// Lets text be selected. On Mac that's set up once the pointer reaches it, because selectable text is slow to make
/// and a page has dozens of values. It then stays selectable, so moving away doesn't lose a selection.
private struct SelectableOnReach: ViewModifier {
	#if os(macOS)
		@State private var isReached = false

		func body(content: Content) -> some View {
			Group {
				if isReached {
					content.textSelection(.enabled)
				} else {
					content
				}
			}
			.onHover { if $0 { isReached = true } }
		}
	#else
		func body(content: Content) -> some View {
			content.textSelection(.enabled)
		}
	#endif
}
