import Defaults
import SwiftUI

/// Label and value rows, split up when a device has more than one screen.
struct SpecRows: View {
	/// Read once here, not by every row.
	@Default(.units) private var units
	@SpecVisibilitySetting private var specVisibility
	@State private var isExpanded = false
	let rows: [SpecRow]
	/// Shows the visible specs first and tucks the rest behind a button.
	var collapsesAdvanced = false
	/// Collapses every row behind the button even when none are visible by default.
	var collapsesWhenAllHidden = false

	private var eligibleRows: [SpecRow] {
		rows.filter { !SpecVisibility.isAlwaysHidden($0.property) }
	}

	private var defaultVisibleRows: [SpecRow] {
		let preferred = eligibleRows.filter { specVisibility.isVisible($0.property) }
		if !preferred.isEmpty || collapsesWhenAllHidden || !collapsesAdvanced {
			return preferred
		}
		// Parts pages often have only advanced specs, so keep non-hidden ones shown rather than opening empty.
		return eligibleRows.filter { !specVisibility.isExplicitlyHidden($0.property) }
	}

	private var hiddenCount: Int {
		guard collapsesAdvanced else { return 0 }
		return eligibleRows.count - defaultVisibleRows.count
	}

	var body: some View {
		let hidden = hiddenCount
		let shown = (hidden > 0 && !isExpanded) ? defaultVisibleRows : eligibleRows
		let groups = shown.reduce(into: [String?]()) { if !$0.contains($1.group) { $0.append($1.group) } }
		if !shown.isEmpty || hidden > 0 {
			VStack(alignment: .leading, spacing: 18) {
				ForEach(groups, id: \.self) { group in
					VStack(alignment: .leading, spacing: 0) {
						if let group {
							Text(group).font(.headline).padding(.bottom, 4)
						}
						let groupRows = shown.filter { $0.group == group }
						ForEach(groupRows) { row in
							SpecRowView(row: row, units: units)
							if row.id != groupRows.last?.id { Divider() }
						}
					}
				}
				if hidden > 0 {
					Button(isExpanded ? "Show Fewer" : "Show \(hidden) More") {
						withAnimation(.snappy) { isExpanded.toggle() }
					}
					.font(.subheadline)
					.buttonStyle(.borderless)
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
			case "wirelessCharging", "chargingCaseQi":
				Label { Text(row.label) } icon: { Image("wirelesscharging").imageScale(.small) }
					.foregroundStyle(.secondary)
			case "magSafe", "chargingCaseMagSafe":
				Label { Text(row.label) } icon: { Image("magsafe.charger").imageScale(.small) }
					.foregroundStyle(.secondary)
			case "bluetooth", "airtagBluetooth":
				Label { Text(row.label) } icon: { Image("bluetooth").imageScale(.small) }
					.foregroundStyle(.secondary)
			case "airtagNFC":
				Label { Text(row.label) } icon: { Image("nfc.app").imageScale(.small) }
					.foregroundStyle(.secondary)
			default:
				Text(row.label).foregroundStyle(.secondary)
		}
	}

	/// The pages this value leads to: parts, or an operating system.
	private var links: [(name: String, route: Route)] {
		if ["launchOS", "latestOS"].contains(row.property.key), let text = row.value.string, let system = catalogue.system(named: text) {
			return [(text, .system(system.id))]
		}
		guard row.property.type == .link || row.property.type == .links else { return [] }
		let variantID = row.spec?.variant
		return row.value.strings.enumerated().compactMap { index, id in
			guard let part = catalogue.parts[id] else { return nil }
			if index == 0, let variantID, let variant = part.variants?.first(where: { $0.id == variantID }) {
				return ("\(part.name) (\(variant.name))", .part(part.id))
			}
			return (part.name, .part(part.id))
		}
	}

	@ViewBuilder private var value: some View {
		if links.isEmpty {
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
						HStack(spacing: 4) {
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
