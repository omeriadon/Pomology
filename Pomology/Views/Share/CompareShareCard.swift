import SwiftUI

/// The specs a comparison card shows: simple ones that differ, one from each section first, in the app's order.
enum ShareCardComparison {
	struct Line: Identifiable {
		let id: String
		let label: String
		let rows: [SpecRow?]
		/// Which devices have the better value. Empty for a tie or when there's no better.
		let best: Set<Int>
	}

	/// `hiddenSpecs` are property keys the comparison has hidden, which the card leaves out too.
	static func lines(for devices: [Device], in catalogue: Catalogue, limit: Int, hiddenSpecs: Set<String> = []) -> [Line] {
		var order: [String] = []
		var samples: [String: SpecRow] = [:]
		for device in devices {
			for row in catalogue.rows(for: device) where samples[row.id] == nil && !hiddenSpecs.contains(row.property.key) {
				order.append(row.id)
				samples[row.id] = row
			}
		}
		let sectionIndex = Dictionary(uniqueKeysWithValues: catalogue.sections.enumerated().map { ($1.id, $0) })
		let sorted = order.enumerated()
			.compactMap { position, id in samples[id].map { (position, $0) } }
			.sorted { lhs, rhs in
				let left = sectionIndex[lhs.1.property.section] ?? .max
				let right = sectionIndex[rhs.1.property.section] ?? .max
				return left == right ? lhs.0 < rhs.0 : left < right
			}
			.map(\.1)
		let differing = sorted
			.filter { $0.property.level == .simple }
			.compactMap { sample in line(for: sample, devices: devices, in: catalogue) }
		var seen = Set<String>()
		var picked = differing.filter { line in
			guard let section = samples[line.id]?.property.section else { return false }
			return seen.insert(section).inserted
		}
		if picked.count < limit {
			picked += differing.filter { line in !picked.contains { $0.id == line.id } }
		}
		let chosen = Set(picked.prefix(limit).map(\.id))
		return differing.filter { chosen.contains($0.id) }
	}

	/// A line when at least two devices have known values that differ.
	private static func line(for sample: SpecRow, devices: [Device], in catalogue: Catalogue) -> Line? {
		let rows = devices.map { catalogue.row(sample.id, for: $0) }
		let known = rows.compactMap(\.self).filter(\.isKnown)
		guard known.count >= 2 else { return nil }
		let values = Set(known.map { [$0.value.description, $0.spec?.variant ?? ""] })
		guard values.count > 1 else { return nil }
		return Line(id: sample.id, label: sample.label, rows: rows, best: best(in: rows, property: sample.property))
	}

	private static func best(in rows: [SpecRow?], property: Property) -> Set<Int> {
		guard let better = property.better else { return [] }
		let ranks = rows.enumerated().compactMap { index, row in row?.rank.map { (index, $0) } }
		guard let low = ranks.map(\.1).min(), let high = ranks.map(\.1).max(), low != high else { return [] }
		let target = better == .higher ? high : low
		return Set(ranks.filter { $0.1 == target }.map(\.0))
	}
}

/// Two or three devices side by side, with the specs that differ.
struct CompareShareCard: View {
	let devices: [Device]
	let style: ShareCardStyle
	let catalogue: Catalogue
	let formatter: SpecFormatter
	/// Property keys hidden in the saved comparison this card is of. Empty for one that isn't saved.
	var hiddenSpecs: Set<String> = []

	var body: some View {
		let lines = ShareCardComparison.lines(for: devices, in: catalogue, limit: devices.count > 2 ? 5 : 6, hiddenSpecs: hiddenSpecs)
		ShareCardFrame(style: style) {
			HStack(alignment: .top, spacing: 12) {
				ForEach(devices) { device in
					VStack(spacing: 8) {
						ShareCardPhoto(device: device, finish: device.finishes.first)
							.frame(height: devices.count > 2 ? 90 : 110)
						Text(device.name)
							.font(.subheadline.weight(.semibold))
							.multilineTextAlignment(.center)
							.lineLimit(2)
							.minimumScaleFactor(0.8)
					}
					.frame(maxWidth: .infinity)
				}
			}
			if lines.isEmpty {
				Text("No differences in the main specs")
					.font(.callout)
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity)
					.padding(.top, 28)
			} else {
				VStack(spacing: 12) {
					ForEach(lines) { line in
						lineView(line)
					}
				}
				.padding(.top, 20)
			}
		}
	}

	private func lineView(_ line: ShareCardComparison.Line) -> some View {
		VStack(spacing: 3) {
			Text(line.label)
				.font(.caption)
				.foregroundStyle(.secondary)
				.lineLimit(1)
			HStack(alignment: .firstTextBaseline, spacing: 12) {
				ForEach(Array(line.rows.enumerated()), id: \.offset) { index, row in
					let isBest = line.best.contains(index)
					HStack(alignment: .firstTextBaseline, spacing: 3) {
						// A symbol as well as weight, so it doesn't rely on colour.
						if isBest {
							Image(systemName: "checkmark.circle.fill")
								.imageScale(.small)
								.foregroundStyle(.green)
						}
						formatter.text(row)
							.fontWeight(isBest ? .semibold : .regular)
							.foregroundStyle(row?.isKnown == true ? .primary : .tertiary)
							.multilineTextAlignment(.center)
							.lineLimit(2)
							.minimumScaleFactor(0.8)
					}
					.font(.footnote)
					.frame(maxWidth: .infinity)
				}
			}
		}
	}
}
