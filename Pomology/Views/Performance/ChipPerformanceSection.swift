import SwiftUI

/// "Around 12,700", rounded because the score comes from different devices.
private func headline(for scores: ChipPerformance.Scores) -> String {
	func rounded(_ value: Double) -> Double {
		let step: Double = value >= 10000 ? 100 : value >= 1000 ? 50 : 10
		return (value / step).rounded() * step
	}
	return scores.count == 1 ? scores.score.scoreText : String(localized: "Around \(rounded(scores.score).scoreText)")
}

/// A chip's Pomology Scores, one row for each device that uses it. Left out when no device has any.
struct ChipPerformanceSection: View {
	@Environment(\.catalogue) private var catalogue
	let part: Part
	@State private var showsLadder = false
	@State private var showsGeekbench = false

	var body: some View {
		let performance = catalogue.performance
		let entries = performance.entries(for: part.id)
		if !entries.isEmpty, let scores = performance.scores(for: part.id) {
			VStack(alignment: .leading, spacing: 0) {
				Text("Performance")
					.font(.title2.bold())
					.padding(.bottom, 6)
					.accessibilityAddTraits(.isHeader)
				Text(headline(for: scores)).font(.headline)
				Text(caption(scores))
					.font(.caption)
					.foregroundStyle(.secondary)
					.padding(.top, 2)
					.padding(.bottom, 8)
				ForEach(entries) { entry in
					VStack(alignment: .leading, spacing: 8) {
						RouteLink(route: .device(entry.deviceID)) {
							HStack {
								VStack(alignment: .leading, spacing: 2) {
									Text(entry.deviceName).multilineTextAlignment(.leading)
									if let variant = entry.variantName {
										Text(variant).font(.caption).foregroundStyle(.secondary)
									}
								}
								Spacer()
								Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(.tertiary)
							}
							.contentShape(.rect)
						}
						ScoreBar(value: entry.score)
					}
					.padding(.vertical, 10)
					if entry.id != entries.last?.id { Divider() }
				}
				if !scores.geekbench.isEmpty {
					Divider()
					DisclosureGroup("Geekbench Scores", isExpanded: $showsGeekbench) {
						GeekbenchTable(scores: scores.geekbench)
							.padding(.top, 8)
					}
					.padding(.vertical, 10)
				}
				if performance.family(for: part.id) != nil {
					Divider()
					Button {
						showsLadder = true
					} label: {
						HStack {
							Label("Compare with Other Chips", systemImage: "chart.bar.xaxis")
							Spacer()
							Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(.tertiary)
						}
						.padding(.vertical, 10)
						.contentShape(.rect)
					}
					.buttonStyle(.plain)
				}
			}
			.sheet(isPresented: $showsLadder) {
				ChipLadderView(families: performance.families, currentID: part.id)
					.hidesTabBar()
			}
		}
	}

	private func caption(_ scores: ChipPerformance.Scores) -> String {
		if scores.count == 1 { return String(localized: "Pomology Score, from one device.") }
		let range = scores.range
		return range.lowerBound == range.upperBound
			? String(localized: "Pomology Score, median of \(scores.count) devices.")
			: String(localized: "Pomology Score, median of \(scores.count) devices, from \(range.lowerBound.scoreText) to \(range.upperBound.scoreText).")
	}
}

/// The chip being viewed stays at the top while the others in its family scroll below, newest first and on the same scale.
/// A menu adds the chips from each other family, so an M-series chip can be compared with an A-series one.
struct ChipLadderView: View {
	@Environment(\.dismiss) private var dismiss
	let families: [ChipPerformance.Family]
	let currentID: String
	/// The titles of the other families added to the list.
	@State private var addedFamilies: Set<String> = []
	/// The titles of the lines to show, such as "M Pro". Empty shows them all.
	@State private var shownLines: Set<String> = []

	private var current: ChipPerformance.Rung? {
		families.lazy.flatMap(\.lines).flatMap(\.rungs).first { $0.chipID == currentID }
	}

	private func isOwn(_ family: ChipPerformance.Family) -> Bool {
		family.lines.contains { $0.rungs.contains { $0.chipID == currentID } }
	}

	/// The lines to compare with, without the chip at the top or any line that had only that chip.
	private func otherLines(adding added: Set<String>) -> [ChipPerformance.Line] {
		families
			.filter { isOwn($0) || added.contains($0.title) }
			.flatMap(\.lines)
			.compactMap { line in
				let rungs = line.rungs.filter { $0.chipID != currentID }
				return rungs.isEmpty ? nil : ChipPerformance.Line(title: line.title, rungs: rungs)
			}
	}

	private func isAdded(_ family: ChipPerformance.Family) -> Binding<Bool> {
		Binding {
			addedFamilies.contains(family.title)
		} set: { isOn in
			if isOn { addedFamilies.insert(family.title) } else { addedFamilies.remove(family.title) }
			// A line that's no longer listed can't stay picked, or the list could be empty.
			shownLines.formIntersection(otherLines(adding: addedFamilies).map(\.title))
		}
	}

	var body: some View {
		let current = current
		let availableLines = otherLines(adding: addedFamilies)
		let rungs = availableLines
			.filter { shownLines.isEmpty || shownLines.contains($0.title) }
			.flatMap(\.rungs)
			.sorted(by: ChipPerformance.Rung.isNewer)
		NavigationStack {
			ScrollView {
				LazyVStack(alignment: .leading, spacing: 8) {
					Text("Median Pomology Score for each chip, on one scale.")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.padding(.bottom, 8)
					ForEach(rungs) { rung in
						RungRow(rung: rung, current: current)
					}
				}
				.frame(maxWidth: 680, alignment: .leading)
				.padding(20)
				.frame(maxWidth: .infinity)
			}
			.safeAreaBar(edge: .top) {
				if let current {
					CurrentChipCard(rung: current)
						.frame(maxWidth: 680)
						.padding(.horizontal, 20)
						.padding(.vertical, 8)
						.frame(maxWidth: .infinity)
				}
			}
			.scrollEdgeEffectStyle(.soft, for: .top)
			.navigationTitle("Compare Chips")
			#if !os(macOS)
				.navigationBarTitleDisplayMode(.inline)
			#endif
				.navigationDestination(for: Route.self) { DestinationView(route: $0) }
				.toolbar {
					ToolbarItem(placement: Self.menuPlacement) {
						Menu("More", systemImage: "ellipsis") {
							Section("Compare With") {
								ForEach(families.filter { !isOwn($0) }) { family in
									Toggle(family.title, isOn: isAdded(family))
								}
							}
						}
					}
					if availableLines.count > 1 {
						ToolbarSpacer(.fixed, placement: Self.menuPlacement)
						ToolbarItem(placement: Self.menuPlacement) {
							KindFilterMenu(
								heading: "Family",
								kinds: availableLines.map(\.title),
								title: { "\($0) Chips" },
								selection: $shownLines
							)
						}
					}
					ToolbarItem(placement: .confirmationAction) {
						Button("Done") { dismiss() }
					}
				}
		}
		// Links here push inside the sheet, even when the window behind swaps its detail column.
		.environment(\.replacesDetail, false)
		#if os(macOS)
			.frame(minWidth: 460, minHeight: 520)
		#endif
	}

	/// Across from Done on iPhone and iPad.
	private static var menuPlacement: ToolbarItemPlacement {
		#if os(macOS)
			.automatic
		#else
			.topBarLeading
		#endif
	}
}

/// The chip the others are compared with.
private struct CurrentChipCard: View {
	let rung: ChipPerformance.Rung

	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			Text(rung.name).font(.headline)
			ScoreBar(value: rung.scores.score)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(12)
		.glassEffect(.regular, in: .rect(cornerRadius: 14))
		.accessibilityElement(children: .contain)
	}
}

private struct RungRow: View {
	let rung: ChipPerformance.Rung
	let current: ChipPerformance.Rung?

	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			RouteLink(route: .part(rung.chipID)) {
				HStack {
					Text(rung.name).font(.headline)
					Spacer()
					Image(systemName: "chevron.right").imageScale(.small).foregroundStyle(.tertiary)
				}
				.contentShape(.rect)
			}
			ScoreBar(value: rung.scores.score)
			if let text = changeText {
				Text(text).font(.caption).foregroundStyle(.secondary)
			}
		}
		.padding(12)
		.background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 14))
	}

	/// "+18% against A18 Pro", from the median of each chip.
	private var changeText: String? {
		guard let current, current.scores.score > 0 else { return nil }
		return String(localized: "\(percent(rung.scores.score / current.scores.score - 1)) against \(current.name)")
	}

	private func percent(_ change: Double) -> String {
		let value = Int((change * 100).rounded())
		return value > 0 ? "+\(value)%" : value < 0 ? "\u{2212}\(-value)%" : "0%"
	}
}
