import SwiftUI

/// "Around 3,650 single-core · 17,900 multi-core", rounded because the scores come from different devices.
private func headline(for scores: ChipPerformance.Scores) -> String? {
	func rounded(_ value: Double) -> Double {
		let step: Double = value >= 10000 ? 100 : value >= 1000 ? 50 : 10
		return (value / step).rounded() * step
	}
	let exact = scores.count == 1
	let parts = [
		scores.single.map { "\((exact ? $0 : rounded($0)).scoreText) single-core" },
		scores.multi.map { "\((exact ? $0 : rounded($0)).scoreText) multi-core" },
	].compactMap(\.self)
	guard !parts.isEmpty else { return nil }
	return (exact ? "" : "Around ") + parts.joined(separator: " · ")
}

/// A chip's Geekbench 6 scores, one row for each device that uses it. Left out when no device has any.
struct ChipPerformanceSection: View {
	@Environment(\.catalogue) private var catalogue
	let part: Part
	@State private var showsLadder = false

	var body: some View {
		let performance = catalogue.performance
		let entries = performance.entries(for: part.id)
		if !entries.isEmpty, let scores = performance.scores(for: part.id) {
			VStack(alignment: .leading, spacing: 0) {
				Text("Performance")
					.font(.title2.bold())
					.padding(.bottom, 6)
					.accessibilityAddTraits(.isHeader)
				if let text = headline(for: scores) {
					Text(text).font(.headline)
				}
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
						ScoreBars(single: entry.single, multi: entry.multi)
					}
					.padding(.vertical, 10)
					if entry.id != entries.last?.id { Divider() }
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
				if let family = performance.family(for: part.id) {
					ChipLadderView(family: family, currentID: part.id)
						.hidesTabBar()
				}
			}
		}
	}

	private func caption(_ scores: ChipPerformance.Scores) -> String {
		var text = "Geekbench 6"
		text += scores.count == 1 ? ", from one device." : ", median of \(scores.count) devices."
		if let range = scores.multiRange, range.lowerBound != range.upperBound {
			text += " Multi-core runs from \(range.lowerBound.scoreText) to \(range.upperBound.scoreText), depending on the device."
		}
		return text
	}
}

/// The chip being viewed stays at the top while every other chip in its family scrolls below, on the same scale.
struct ChipLadderView: View {
	@Environment(\.dismiss) private var dismiss
	let family: ChipPerformance.Family
	let currentID: String

	private var current: ChipPerformance.Rung? {
		family.lines.lazy.flatMap(\.rungs).first { $0.chipID == currentID }
	}

	/// The family without the chip at the top, leaving out a line that had only that chip.
	private var otherLines: [ChipPerformance.Line] {
		family.lines.compactMap { line in
			let rungs = line.rungs.filter { $0.chipID != currentID }
			return rungs.isEmpty ? nil : ChipPerformance.Line(title: line.title, rungs: rungs)
		}
	}

	var body: some View {
		let current = current
		NavigationStack {
			ScrollView {
				LazyVStack(alignment: .leading, spacing: 28) {
					Text("Median Geekbench 6 scores for each chip, on one scale.")
						.font(.subheadline)
						.foregroundStyle(.secondary)
					ForEach(otherLines) { line in
						VStack(alignment: .leading, spacing: 8) {
							if family.lines.count > 1 {
								Text("\(line.title) Chips")
									.font(.title3.bold())
									.accessibilityAddTraits(.isHeader)
							}
							ForEach(line.rungs) { rung in
								RungRow(rung: rung, current: current)
							}
						}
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
			.navigationTitle(family.title)
			#if !os(macOS)
				.navigationBarTitleDisplayMode(.inline)
			#endif
				.navigationDestination(for: Route.self) { DestinationView(route: $0) }
				.toolbar {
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
}

/// The chip the others are compared with.
private struct CurrentChipCard: View {
	let rung: ChipPerformance.Rung

	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			HStack {
				Text(rung.name).font(.headline)
				Text("This Chip")
					.font(.caption2.weight(.semibold))
					.padding(.horizontal, 6)
					.padding(.vertical, 2)
					.background(.tint.opacity(0.18), in: .capsule)
					.foregroundStyle(.tint)
			}
			ScoreBars(single: rung.scores.single, multi: rung.scores.multi)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(12)
		.glassEffect(.regular, in: .rect(cornerRadius: 14))
		.overlay {
			RoundedRectangle(cornerRadius: 14).strokeBorder(.tint.opacity(0.5), lineWidth: 1.5)
		}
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
			ScoreBars(single: rung.scores.single, multi: rung.scores.multi)
			if let text = changeText {
				Text(text).font(.caption).foregroundStyle(.secondary)
			}
		}
		.padding(12)
		.background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 14))
	}

	/// "Multi-core +18% against A18 Pro", from the median of each chip.
	private var changeText: String? {
		guard let current else { return nil }
		let parts = [
			change(from: current.scores.single, to: rung.scores.single).map { "Single-core \(percent($0))" },
			change(from: current.scores.multi, to: rung.scores.multi).map { "Multi-core \(percent($0))" },
		].compactMap(\.self)
		guard !parts.isEmpty else { return nil }
		return parts.joined(separator: " · ") + " against " + current.name
	}

	private func change(from old: Double?, to new: Double?) -> Double? {
		guard let old, let new, old > 0 else { return nil }
		return (new - old) / old
	}

	private func percent(_ change: Double) -> String {
		let value = Int((change * 100).rounded())
		return value > 0 ? "+\(value)%" : value < 0 ? "\u{2212}\(-value)%" : "0%"
	}
}
