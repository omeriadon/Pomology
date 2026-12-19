import SwiftUI

/// Which Geekbench 6 measure a bar shows.
enum ScoreKind {
	case single, multi

	var title: String {
		switch self {
			case .single: "Single-Core"
			case .multi: "Multi-Core"
		}
	}

	var tint: Color {
		switch self {
			case .single: .accentColor
			case .multi: .indigo
		}
	}
}

extension Double {
	/// A score with thousands separators, such as "17,900".
	var scoreText: String { formatted(.number.precision(.fractionLength(0))) }
}

/// A score as a labelled bar. Bars of the same kind share one scale across the catalogue, so they line up
/// across chips, devices and screens.
struct ScoreBar: View {
	let kind: ScoreKind
	let value: Double
	/// The highest score in the catalogue for this kind.
	let maximum: Double
	@State private var isShown = false

	private var fraction: Double { maximum > 0 ? min(value / maximum, 1) : 0 }

	var body: some View {
		VStack(alignment: .leading, spacing: 4) {
			HStack(alignment: .firstTextBaseline) {
				Text(kind.title).foregroundStyle(.secondary)
				Spacer(minLength: 8)
				Text(value.scoreText).fontWeight(.semibold).monospacedDigit()
			}
			.font(.caption)
			Capsule()
				.fill(.quaternary)
				.frame(height: 8)
				.overlay(alignment: .leading) {
					GeometryReader { proxy in
						Capsule()
							.fill(kind.tint.gradient)
							.frame(width: max(8, proxy.size.width * (isShown ? fraction : 0)))
					}
				}
		}
		.accessibilityElement(children: .ignore)
		.accessibilityLabel("\(kind.title) \(value.scoreText)")
		.onAppear {
			guard !isShown else { return }
			withAnimation(.smooth(duration: 0.7)) { isShown = true }
		}
	}
}

/// Single-core and multi-core bars for one set of scores. A score that's unknown has no bar.
struct ScoreBars: View {
	@Environment(\.catalogue) private var catalogue
	let single: Double?
	let multi: Double?

	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			if let single {
				ScoreBar(kind: .single, value: single, maximum: catalogue.performance.maxSingle)
			}
			if let multi {
				ScoreBar(kind: .multi, value: multi, maximum: catalogue.performance.maxMulti)
			}
		}
	}
}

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

/// Every chip in a family on the same scale, with the one being viewed highlighted.
struct ChipLadderView: View {
	@Environment(\.dismiss) private var dismiss
	let family: ChipPerformance.Family
	let currentID: String

	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(alignment: .leading, spacing: 28) {
					Text("Median Geekbench 6 scores for each chip, on one scale.")
						.font(.subheadline)
						.foregroundStyle(.secondary)
					ForEach(family.lines) { line in
						VStack(alignment: .leading, spacing: 8) {
							if family.lines.count > 1 {
								Text("\(line.title) Chips")
									.font(.title3.bold())
									.accessibilityAddTraits(.isHeader)
							}
							ForEach(line.rungs) { rung in
								RungRow(rung: rung, isCurrent: rung.chipID == currentID)
							}
						}
					}
				}
				.frame(maxWidth: 680, alignment: .leading)
				.padding(20)
				.frame(maxWidth: .infinity)
			}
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

private struct RungRow: View {
	let rung: ChipPerformance.Rung
	let isCurrent: Bool

	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			RouteLink(route: .part(rung.chipID)) {
				HStack {
					Text(rung.name).font(.headline)
					if isCurrent {
						Text("This Chip")
							.font(.caption2.weight(.semibold))
							.padding(.horizontal, 6)
							.padding(.vertical, 2)
							.background(.tint.opacity(0.18), in: .capsule)
							.foregroundStyle(.tint)
					}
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
		.background(isCurrent ? AnyShapeStyle(.tint.opacity(0.1)) : AnyShapeStyle(.quaternary.opacity(0.4)), in: .rect(cornerRadius: 14))
		.overlay {
			if isCurrent { RoundedRectangle(cornerRadius: 14).strokeBorder(.tint.opacity(0.5), lineWidth: 1.5) }
		}
		.accessibilityAddTraits(isCurrent ? .isSelected : [])
	}

	/// "Multi-core +18% over A18 Pro", from the median of each chip.
	private var changeText: String? {
		guard let name = rung.predecessorName else { return nil }
		let parts = [
			rung.singleChange.map { "Single-core \(percent($0))" },
			rung.multiChange.map { "Multi-core \(percent($0))" },
		].compactMap(\.self)
		guard !parts.isEmpty else { return nil }
		let isUp = (rung.multiChange ?? rung.singleChange ?? 0) >= 0
		return parts.joined(separator: " · ") + (isUp ? " over " : " against ") + name
	}

	private func percent(_ change: Double) -> String {
		let value = Int((change * 100).rounded())
		return value > 0 ? "+\(value)%" : value < 0 ? "\u{2212}\(-value)%" : "0%"
	}
}

/// Geekbench 6 bars for devices side by side in Compare. Shows nothing when no device has a score.
struct ComparePerformance: View {
	@Environment(\.catalogue) private var catalogue
	let devices: [Device]

	var body: some View {
		let scores = devices.map { device in
			(device.specs["geekbenchSingleCore"]?.value.number, device.specs["geekbenchMultiCore"]?.value.number)
		}
		if scores.contains(where: { $0.0 != nil || $0.1 != nil }) {
			VStack(alignment: .leading, spacing: 10) {
				Label("Geekbench 6", systemImage: "speedometer")
					.font(.title3.bold())
					.accessibilityAddTraits(.isHeader)
				HStack(alignment: .top, spacing: 12) {
					ForEach(Array(zip(devices, scores).enumerated()), id: \.offset) { _, pair in
						VStack(alignment: .leading, spacing: 8) {
							if pair.1.0 == nil, pair.1.1 == nil {
								Text("Unknown").font(.caption).foregroundStyle(.tertiary)
							}
							ScoreBars(single: pair.1.0, multi: pair.1.1)
						}
						.frame(maxWidth: .infinity, alignment: .leading)
						.accessibilityElement(children: .contain)
					}
				}
			}
			.padding(.horizontal, 12)
		}
	}
}
