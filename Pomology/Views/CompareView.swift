import SwiftUI

struct CompareView: View {
	/// One spec lined up across the chosen devices.
	private struct Line: Identifiable {
		let id: String
		let label: String
		let property: Property
		let rows: [SpecRow?]

		/// Unknown isn't a difference. Two known values, or only some devices having a spec, can be.
		var isDifferent: Bool {
			guard rows.contains(where: { $0?.isKnown == true }) else { return false }
			if rows.contains(where: { $0 == nil }) { return true }
			return Set(rows.compactMap { $0 }.filter(\.isKnown).map { [$0.value.description, $0.spec?.variant ?? ""] }).count > 1
		}

		/// Which devices have the best value. Empty if it's a tie or there's no better.
		var best: Set<Int> {
			guard let better = property.better else { return [] }
			let ranks = rows.enumerated().compactMap { index, row in row?.rank.map { (index, $0) } }
			guard let low = ranks.map(\.1).min(), let high = ranks.map(\.1).max(), low != high else { return [] }
			let target = better == .higher ? high : low
			return Set(ranks.filter { $0.1 == target }.map(\.0))
		}
	}

	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@AppStorage(Setting.units) private var units = UnitSystem.metric
	@AppStorage(Setting.showsAdvanced) private var showsAdvanced = false
	@AppStorage(Setting.differencesOnly) private var differencesOnly = true
	@AppStorage(Setting.highlightsBetter) private var highlightsBetter = true
	let category: DeviceCategory

	var body: some View {
		let devices = browser.comparedIDs(for: category).compactMap(catalogue.device)
		Group {
			if devices.count < 2 {
				ContentUnavailableView {
					Label("Compare Devices", systemImage: "square.split.2x1")
				} description: {
					Text(devices.isEmpty ? "Choose two or three devices to see what's different." : "Choose one more to compare with \(devices[0].name).")
				} actions: {
					CompareAddMenu(category: category).buttonStyle(.borderedProminent)
				}
			} else {
				comparison(devices)
			}
		}
	}

	private func comparison(_ devices: [Device]) -> some View {
		let all = lines(for: devices)
		let matching = differencesOnly ? all.filter(\.isDifferent) : all
		let visible = matching.filter { showsAdvanced || $0.property.level == .simple }
		let hiddenCount = all.filter { $0.isDifferent && $0.property.level == .advanced }.count
		let formatter = SpecFormatter(units: units, catalogue: catalogue)
		let sectionTitles = Dictionary(uniqueKeysWithValues: catalogue.sections.map { ($0.id, $0.title) })
		let tokens = browser.compareSearch.trimmingCharacters(in: .whitespaces).split(separator: " ")
		let filtered = tokens.isEmpty ? visible : visible.filter { line in
			let values = line.rows.map { formatter.plain($0) }
			let searchable = ([line.label, sectionTitles[line.property.section] ?? ""] + values).joined(separator: " ")
			return tokens.allSatisfy { searchable.localizedStandardContains($0) }
		}
		return ScrollView {
			LazyVStack(alignment: .leading, spacing: 26, pinnedViews: .sectionHeaders) {
				Section {
					if !tokens.isEmpty && filtered.isEmpty {
						ContentUnavailableView.search(text: browser.compareSearch)
							.padding(.top, 24)
					} else {
						ForEach(catalogue.sections) { section in
							let lines = filtered.filter { $0.property.section == section.id }
							if !lines.isEmpty {
								VStack(alignment: .leading, spacing: 10) {
									Label(section.title, systemImage: section.symbol)
										.font(.title3.bold())
										.accessibilityAddTraits(.isHeader)
									ForEach(lines) { line in
										lineView(line, devices: devices)
										if line.id != lines.last?.id { Divider() }
									}
								}
								// Lines the values up with the device names above.
								.padding(.horizontal, 12)
							}
						}
						if !showsAdvanced, hiddenCount > 0 {
							Button("\(hiddenCount) more differences in Advanced") { showsAdvanced = true }
								.frame(maxWidth: .infinity)
						}
					}
				} header: {
					deviceHeader(devices)
				}
			}
			.padding(.horizontal)
			.padding(.bottom)
			.frame(maxWidth: 980)
			.frame(maxWidth: .infinity)
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
	}

	private func deviceHeader(_ devices: [Device]) -> some View {
		HStack(alignment: .top, spacing: 12) {
			ForEach(devices) { device in
				let group = catalogue.group(device.id)
				VStack(alignment: .leading, spacing: 4) {
					NavigationLink(value: Route.device(device.id)) {
						Text(group?.name ?? device.name).font(.headline).multilineTextAlignment(.leading)
					}
					.buttonStyle(.plain)
					if let group, group.hasMultipleSizes {
						Menu {
							ForEach(group.variants) { variant in
								Button {
									browser.replaceCompared(device, with: variant)
								} label: {
									if variant.id == device.id {
										Label(variant.sizeLabel ?? variant.name, systemImage: "checkmark")
									} else {
										Text(variant.sizeLabel ?? variant.name)
									}
								}
								.disabled(variant.id != device.id && browser.isCompared(variant))
							}
						} label: {
							HStack(spacing: 3) {
								Text(device.sizeLabel ?? device.name)
								Image(systemName: "chevron.up.chevron.down")
									.imageScale(.small)
							}
							.font(.caption)
							.foregroundStyle(.secondary)
						}
						#if os(macOS)
						.menuStyle(.borderlessButton)
						#endif
					}
					Button("Remove", systemImage: "xmark.circle.fill") { browser.toggleCompared(device) }
						.labelStyle(.iconOnly)
						.buttonStyle(.plain)
						.foregroundStyle(.secondary)
						.accessibilityLabel("Remove \(device.name)")
				}
				.frame(maxWidth: .infinity, alignment: .leading)
			}
		}
		.padding(12)
		.glassEffect(in: .rect(cornerRadius: 18))
		.padding(.top, 8)
	}

	private func lineView(_ line: Line, devices: [Device]) -> some View {
		let formatter = SpecFormatter(units: units, catalogue: catalogue)
		let best = highlightsBetter ? line.best : []
		return VStack(alignment: .leading, spacing: 4) {
			Text(line.label).font(.caption).foregroundStyle(.secondary)
			HStack(alignment: .top, spacing: 12) {
				ForEach(Array(zip(devices, line.rows).enumerated()), id: \.offset) { index, pair in
					let isBest = best.contains(index)
					HStack(alignment: .firstTextBaseline, spacing: 4) {
						// A symbol as well as weight, so it doesn't rely on colour.
						if isBest { Image(systemName: "checkmark.circle.fill").imageScale(.small).foregroundStyle(.green) }
						formatter.text(pair.1)
							.fontWeight(isBest ? .semibold : .regular)
							.foregroundStyle(pair.1?.isKnown == true ? .primary : .tertiary)
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					.accessibilityElement(children: .ignore)
					.accessibilityLabel("\(pair.0.name), \(line.label): \(formatter.plain(pair.1))\(isBest ? ", better" : "")")
				}
			}
		}
		.padding(.vertical, 2)
	}

	private func lines(for devices: [Device]) -> [Line] {
		var order: [String] = []
		var samples: [String: SpecRow] = [:]
		for device in devices {
			for row in catalogue.rows(for: device) where samples[row.id] == nil {
				order.append(row.id)
				samples[row.id] = row
			}
		}
		let hasSecondScreen = samples.keys.contains { $0.hasPrefix("screen.1.") }
		return order.compactMap { id in
			guard let sample = samples[id] else { return nil }
			var label = sample.label
			if hasSecondScreen, id.hasPrefix("screen.") {
				label += id.hasPrefix("screen.0.") ? " (Main Screen)" : " (Second Screen)"
			}
			return Line(id: id, label: label, property: sample.property, rows: devices.map { catalogue.row(id, for: $0) })
		}
	}
}

struct CompareAddMenu: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	let category: DeviceCategory

	var body: some View {
		Menu("Add Device", systemImage: "plus") {
			ForEach(catalogue.groups(in: category)) { group in
				let available = group.variants.filter { !browser.isCompared($0) }
				if !available.isEmpty {
					if group.hasMultipleSizes {
						Menu(group.name) {
							ForEach(available) { variant in
								Button(variant.sizeLabel ?? variant.name) { browser.toggleCompared(variant) }
							}
						}
					} else {
						Button(group.name) { browser.toggleCompared(available[0]) }
					}
				}
			}
		}
	}
}

extension JSONValue: CustomStringConvertible {
	nonisolated var description: String {
		switch self {
		case .null: "null"
		case .bool(let value): String(value)
		case .number(let value): String(value)
		case .string(let value): value
		case .array(let values): values.map(\.description).joined(separator: ",")
		case .object(let values): values.sorted { $0.key < $1.key }.map { "\($0.key):\($0.value)" }.joined(separator: ",")
		}
	}
}
