import SwiftUI

/// A device's scores from the newest Geekbench version it has. Tapping them shows its scores from every version.
/// On iPhone and iPad the rows lift into a card with Portal, as the status tag does. The Mac shows it in a popover.
struct GeekbenchRows: View {
	private let results: [GeekbenchResult]
	private let units: UnitSystem
	/// The card and the rows are the same width, so the rows keep their place as the card opens around them.
	@State private var width: CGFloat = 0
	#if !canImport(UIKit)
		@State private var isShowing = false
	#endif

	init(rows: [SpecRow], units: UnitSystem) {
		results = GeekbenchResult.results(from: rows)
		self.units = units
	}

	static func includes(_ row: SpecRow) -> Bool {
		row.property.key.hasPrefix(GeekbenchResult.keyPrefix)
	}

	var body: some View {
		if let latest = results.first {
			if results.count == 1 {
				// Nothing more to show, so there's nothing to open.
				ForEach(latest.rows) { row in
					SpecRowView(row: row, units: units)
					if row.id != latest.rows.last?.id { Divider() }
				}
			} else {
				lifting(latest)
					.frame(minWidth: 0, maxWidth: .infinity)
					.onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
					.padding(.vertical, GeekbenchInsets.outside)
			}
		}
	}

	@ViewBuilder private func lifting(_ latest: GeekbenchResult) -> some View {
		let lines = GeekbenchLines(result: latest, units: units)
			.accessibilityHint("Shows scores from every Geekbench version")
		#if canImport(UIKit)
			if width > 0 {
				LiftCard(pop: 0.15, hasGlass: false) {
					lines.frame(width: width)
				} card: {
					GeekbenchCard(results: results, units: units)
						.frame(width: width)
				}
			} else {
				lines
			}
		#else
			Button {
				isShowing = true
			} label: {
				lines
					.background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 14))
					.contentShape(.rect(cornerRadius: 14))
			}
			.buttonStyle(.plain)
			.popover(isPresented: $isShowing, arrowEdge: .bottom) {
				GeekbenchCard(results: results, units: units)
					.frame(width: 340)
			}
		#endif
	}
}

/// Space for the box the rows have on the Mac. On iPhone and iPad they have none, so they line up with the rows around them.
private enum GeekbenchInsets {
	#if canImport(UIKit)
		static let sides: CGFloat = 0
		static let outside: CGFloat = 0
		/// Keeps the last line clear of the card's rounded corners, which still clip it.
		static let bottom: CGFloat = 30
	#else
		static let sides: CGFloat = 14
		static let outside: CGFloat = 9
		static let bottom: CGFloat = 18
	#endif
}

/// One Geekbench version's scores for a device.
private struct GeekbenchResult: Identifiable {
	static let keyPrefix = "geekbench"

	let version: Int
	var single: SpecRow?
	/// Geekbench 2's one score is here, because it uses every core.
	var multi: SpecRow?

	var id: Int { version }
	var title: String { "Geekbench \(version)" }
	var rows: [SpecRow] { [single, multi].compactMap(\.self) }

	/// The scores in `rows` by version, newest first.
	static func results(from rows: [SpecRow]) -> [GeekbenchResult] {
		var byVersion: [Int: GeekbenchResult] = [:]
		for row in rows where row.isKnown {
			// Geekbench 6 came first in the catalogue, so its keys have no number.
			let version = Int(row.property.key.dropFirst(keyPrefix.count).prefix(while: \.isNumber)) ?? 6
			var result = byVersion[version] ?? GeekbenchResult(version: version)
			if row.property.key.hasSuffix("SingleCore") {
				result.single = row
			} else {
				result.multi = row
			}
			byVersion[version] = result
		}
		return byVersion.values.sorted { $0.version > $1.version }
	}
}

/// The newest version's scores, a row each. These are what lift off the page.
private struct GeekbenchLines: View {
	@Environment(\.catalogue) private var catalogue
	let result: GeekbenchResult
	let units: UnitSystem

	var body: some View {
		VStack(spacing: 0) {
			ForEach(result.rows) { row in
				HStack(alignment: .firstTextBaseline, spacing: 16) {
					Text(row.label).foregroundStyle(.secondary)
					Spacer(minLength: 0)
					SpecFormatter(units: units, catalogue: catalogue).text(row)
				}
				.padding(.vertical, 9)
				.contentShape(.rect)
				.sourceMenu(row.source)
				if row.id != result.rows.last?.id { Divider() }
			}
		}
		.padding(.horizontal, GeekbenchInsets.sides)
		.accessibilityElement(children: .combine)
	}
}

/// Every version's scores: the newest at the top, where its rows land, then the earlier ones in a table.
private struct GeekbenchCard: View {
	@Environment(\.catalogue) private var catalogue
	@ScaledMetric private var scoreWidth: CGFloat = 72
	let results: [GeekbenchResult]
	let units: UnitSystem

	var body: some View {
		VStack(alignment: .leading, spacing: 0) {
			if let latest = results.first {
				GeekbenchLines(result: latest, units: units)
					.liftSlot(true)
			}
			VStack(alignment: .leading, spacing: 0) {
				line {
					Text("Earlier Versions")
				} single: {
					Text("Single")
				} multi: {
					Text("Multi")
				}
				.font(.footnote.weight(.semibold))
				.foregroundStyle(.secondary)
				.padding(.top, 16)
				.padding(.bottom, 4)
				.accessibilityHidden(true)
				ForEach(results.dropFirst()) { result in
					Divider()
					line {
						Text(result.title).foregroundStyle(.secondary)
					} single: {
						score(result.single)
					} multi: {
						score(result.multi)
					}
					.padding(.vertical, 9)
					.contentShape(.rect)
					.accessibilityElement(children: .ignore)
					.accessibilityLabel(result.title)
					.accessibilityValue(spoken(result))
					.sourceMenu(result.rows.first?.source)
				}
				Text("Scores can't be compared across Geekbench versions.")
					.font(.footnote)
					.foregroundStyle(.secondary)
					.fixedSize(horizontal: false, vertical: true)
					.padding(.top, 8)
			}
			.padding(.horizontal, GeekbenchInsets.sides)
		}
		.padding(.top, 8)
		.padding(.bottom, GeekbenchInsets.bottom)
	}

	private func line(
		@ViewBuilder title: () -> some View,
		@ViewBuilder single: () -> some View,
		@ViewBuilder multi: () -> some View
	) -> some View {
		HStack(alignment: .firstTextBaseline, spacing: 8) {
			title()
			Spacer(minLength: 0)
			Group {
				single()
				multi()
			}
			.lineLimit(1)
			.minimumScaleFactor(0.6)
			.frame(width: scoreWidth, alignment: .trailing)
		}
	}

	private func score(_ row: SpecRow?) -> some View {
		SpecFormatter(units: units, catalogue: catalogue).text(row)
			.foregroundStyle(row == nil ? .tertiary : .primary)
	}

	private func spoken(_ result: GeekbenchResult) -> String {
		let formatter = SpecFormatter(units: units, catalogue: catalogue)
		return [
			result.single.map { String(localized: "Single-core \(formatter.plain($0))") },
			result.multi.map { String(localized: "Multi-core \(formatter.plain($0))") },
		].compactMap(\.self).joined(separator: ", ")
	}
}

private extension View {
	func sourceMenu(_ source: Source?) -> some View {
		contextMenu {
			if let source {
				Link(destination: source.url) { Label("Open Source", systemImage: "safari") }
			}
		}
	}
}
