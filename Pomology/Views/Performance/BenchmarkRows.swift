import SwiftUI

/// A device's Pomology Score. Tapping it shows its scores from every Geekbench version.
/// A device that has no Pomology Score yet leads with its newest Geekbench version instead.
/// On iPhone and iPad the rows lift into a card with Portal, as the status tag does. The Mac shows it in a popover.
struct BenchmarkRows: View {
	/// The rows on the page.
	private let lead: [SpecRow]
	/// The Geekbench versions in the card, newest first.
	private let results: [GeekbenchResult]
	private let units: UnitSystem
	/// The card and the rows are the same width, so the rows keep their place as the card opens around them.
	@State private var width: CGFloat = 0
	#if !canImport(UIKit)
		@State private var isShowing = false
	#endif

	init(rows: [SpecRow], units: UnitSystem) {
		let versions = GeekbenchResult.results(from: rows)
		if let score = rows.first(where: { $0.property.key == Benchmark.scoreKey && $0.isKnown }) {
			lead = [score]
			results = versions
		} else {
			lead = versions.first?.rows ?? []
			results = Array(versions.dropFirst())
		}
		self.units = units
	}

	var body: some View {
		if results.isEmpty {
			// Nothing more to show, so there's nothing to open.
			ForEach(lead) { row in
				SpecRowView(row: row, units: units)
				if row.id != lead.last?.id { Divider() }
			}
		} else {
			lifting
				.frame(minWidth: 0, maxWidth: .infinity)
				.onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
				.padding(.vertical, BenchmarkInsets.outside)
		}
	}

	@ViewBuilder private var lifting: some View {
		let lines = BenchmarkLines(rows: lead, units: units)
			.accessibilityHint("Shows scores from every Geekbench version")
		#if canImport(UIKit)
			if width > 0 {
				LiftCard(pop: 0.15, hasGlass: false) {
					lines.frame(width: width)
				} card: {
					BenchmarkCard(lead: lead, results: results, units: units)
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
				BenchmarkCard(lead: lead, results: results, units: units)
					.frame(width: 340)
			}
		#endif
	}
}

/// Space for the box the rows have on the Mac. On iPhone and iPad they have none, so they line up with the rows around them.
private enum BenchmarkInsets {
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
	let version: Int
	var single: SpecRow?
	/// Geekbench 2's one score is here, because it uses every core.
	var multi: SpecRow?

	var id: Int { version }
	var title: String { "Geekbench \(version)" }
	var rows: [SpecRow] { [single, multi].compactMap(\.self) }

	/// The scores in `rows` by version, newest first.
	static func results(from rows: [SpecRow]) -> [GeekbenchResult] {
		let known = Dictionary(rows.filter(\.isKnown).map { ($0.property.key, $0) }, uniquingKeysWith: { first, _ in first })
		return Benchmark.versions.compactMap { version in
			let single = Benchmark.singleKey(version).flatMap { known[$0] }
			let multi = known[Benchmark.multiKey(version)]
			return single == nil && multi == nil ? nil : GeekbenchResult(version: version, single: single, multi: multi)
		}
	}
}

/// The leading scores, a row each. These are what lift off the page.
private struct BenchmarkLines: View {
	@Environment(\.catalogue) private var catalogue
	let rows: [SpecRow]
	let units: UnitSystem

	var body: some View {
		VStack(spacing: 0) {
			ForEach(rows) { row in
				HStack(alignment: .firstTextBaseline, spacing: 16) {
					Text(row.label).foregroundStyle(.secondary)
					Spacer(minLength: 0)
					SpecFormatter(units: units, catalogue: catalogue).text(row)
				}
				.padding(.vertical, 9)
				.contentShape(.rect)
				.sourceMenu(row.source)
				if row.id != rows.last?.id { Divider() }
			}
		}
		.padding(.horizontal, BenchmarkInsets.sides)
		.accessibilityElement(children: .combine)
	}
}

/// Every score: the leading ones at the top, where their rows land, then each Geekbench version in a table.
private struct BenchmarkCard: View {
	@Environment(\.catalogue) private var catalogue
	@ScaledMetric private var scoreWidth: CGFloat = 72
	let lead: [SpecRow]
	let results: [GeekbenchResult]
	let units: UnitSystem

	private var hasScore: Bool { lead.first?.property.key == Benchmark.scoreKey }

	var body: some View {
		VStack(alignment: .leading, spacing: 0) {
			BenchmarkLines(rows: lead, units: units)
				.liftSlot(true)
			VStack(alignment: .leading, spacing: 0) {
				line {
					Text(hasScore ? "Worked Out From" : "Earlier Versions")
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
				ForEach(results) { result in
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
				Text(hasScore
					? "Pomology Score can be compared across every iPhone, iPad and Mac. The M1 MacBook Air is 10,000."
					: "Scores can't be compared across Geekbench versions.")
					.font(.footnote)
					.foregroundStyle(.secondary)
					.fixedSize(horizontal: false, vertical: true)
					.padding(.top, 8)
			}
			.padding(.horizontal, BenchmarkInsets.sides)
		}
		.padding(.top, 8)
		.padding(.bottom, BenchmarkInsets.bottom)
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

/// Scores from each Geekbench version in a table, for a chip rather than one device.
struct GeekbenchTable: View {
	let scores: [GeekbenchScores]

	var body: some View {
		Grid(alignment: .trailing, horizontalSpacing: 20, verticalSpacing: 9) {
			GridRow {
				Text("Median").frame(maxWidth: .infinity, alignment: .leading)
				Text("Single")
				Text("Multi")
			}
			.font(.footnote.weight(.semibold))
			.foregroundStyle(.secondary)
			ForEach(scores) { result in
				Divider()
				GridRow {
					Text(result.title)
						.foregroundStyle(.secondary)
						.frame(maxWidth: .infinity, alignment: .leading)
					value(result.single)
					value(result.multi)
				}
			}
		}
	}

	private func value(_ score: Double?) -> some View {
		Text(score?.scoreText ?? "–")
			.monospacedDigit()
			.foregroundStyle(score == nil ? .tertiary : .primary)
	}
}

#if DEBUG
	private struct BenchmarkCardPreview: View {
		@Environment(\.catalogue) private var catalogue
		let id: String

		var body: some View {
			if let device = catalogue.device(id) {
				let rows = catalogue.rows(for: device).filter { Benchmark.includes($0.property) }
				VStack(spacing: 40) {
					BenchmarkRows(rows: rows, units: .metric)
					BenchmarkCard(lead: rows.filter { $0.property.key == Benchmark.scoreKey }, results: GeekbenchResult.results(from: rows), units: .metric)
				}
				.padding(20)
				.fontDesign(.monospaced)
			}
		}
	}

	#Preview("Phone", traits: .fixedLayout(width: 393, height: 700)) {
		BenchmarkCardPreview(id: "macbook-pro-16-inch-2019").preferredColorScheme(.light)
	}

	#Preview("One version, dark", traits: .fixedLayout(width: 393, height: 500)) {
		BenchmarkCardPreview(id: "iphone-1st-generation").preferredColorScheme(.dark)
	}
#endif
