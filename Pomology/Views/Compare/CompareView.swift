import Defaults
import SwiftData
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
			return Set(rows.compactMap(\.self).filter(\.isKnown).map { [$0.value.description, $0.spec?.variant ?? ""] }).count > 1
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
	@Environment(\.modelContext) private var context
	@Query private var comparisons: [SavedComparison]
	@Default(.units) private var units
	@SpecVisibilitySetting private var specVisibility
	@Default(.differencesOnly) private var differencesOnly
	@Default(.highlightsBetter) private var highlightsBetter
	@Namespace private var sheets
	@State private var sheet: CompareSheet?
	@State private var isSharing = false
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
					SavedComparisonsButton(
						sourceID: CompareSheet.savedEmptySourceID,
						namespace: sheets,
						isProminent: true
					) { sheet = $0 }
				}
			} else {
				comparison(devices)
			}
		}
		.sheet(item: $sheet) { shown in
			sheetContent(shown, devices: devices)
				.hidesTabBar()
		}
		// ⌘S in the menu bar, for the same comparison as the save button.
		.focusedSceneValue(\.saveComparison, devices.count >= 2 ? SaveComparisonCommand(
			isSaved: comparisons.contains { $0.matches(devices.map(\.id), in: category) },
			perform: { sheet = .save }
		) : nil)
	}

	@ViewBuilder private func sheetContent(_ shown: CompareSheet, devices: [Device]) -> some View {
		switch shown {
			case .save:
				NavigationStack {
					SaveComparisonSheet(category: category, devices: devices)
				}
				.presentationDetents([.fraction(0.5)])
				.compareSheetZoom(from: shown.sourceID, in: sheets)
			case .saved:
				NavigationStack {
					SavedComparisonsSheet()
				}
				.presentationDetents([.fraction(0.6), .large])
				.compareSheetZoom(from: shown.sourceID, in: sheets)
		}
	}

	private func comparison(_ devices: [Device]) -> some View {
		let everything = lines(for: devices)
		// Only a saved comparison hides specs, and changing the devices makes it a different comparison, so everything shows again.
		let saved = comparisons.filter { $0.matches(devices.map(\.id), in: category) }
		let hiddenKeys = Set(saved.flatMap(\.hiddenSpecs))
		let all = everything.filter { !hiddenKeys.contains($0.property.key) }
		let hiddenList = hiddenProperties(in: everything, hiddenKeys: hiddenKeys)
		let matching = differencesOnly ? all.filter(\.isDifferent) : all
		let visible = matching.filter { specVisibility.isVisible($0.property) }
		let hiddenCount = all.filter {
			$0.isDifferent && !specVisibility.isVisible($0.property) && !specVisibility.hiddenSpecs.contains($0.property.key)
		}.count
		let formatter = SpecFormatter(units: units, catalogue: catalogue)
		let sectionTitles = Dictionary(uniqueKeysWithValues: catalogue.sections.map { ($0.id, $0.title) })
		let compareSearch = browser.compareSearch(for: category)
		let tokens = compareSearch.trimmingCharacters(in: .whitespaces).split(separator: " ")
		let filtered = tokens.isEmpty ? visible : visible.filter { line in
			let values = line.rows.map { formatter.plain($0) }
			let searchable = ([line.label, sectionTitles[line.property.section] ?? ""] + values).joined(separator: " ")
			return tokens.allSatisfy { searchable.localizedStandardContains($0) }
		}
		return ScrollView {
			LazyVStack(alignment: .leading, spacing: 26, pinnedViews: .sectionHeaders) {
				Section {
					if !hiddenList.isEmpty {
						hiddenSpecsMenu(hiddenList, saved: saved)
					}
					if !tokens.isEmpty, filtered.isEmpty {
						ContentUnavailableView.search(text: compareSearch)
							.padding(.top, 24)
					} else {
						if tokens.isEmpty { ComparePerformance(devices: devices) }
						ForEach(catalogue.sections) { section in
							let lines = filtered.filter { $0.property.section == section.id }
							if !lines.isEmpty {
								VStack(alignment: .leading, spacing: 10) {
									Label(section.title, systemImage: section.symbol)
										.font(.title3.bold())
										.accessibilityAddTraits(.isHeader)
									ForEach(lines) { line in
										lineView(line, devices: devices)
											.contextMenu {
												if !saved.isEmpty {
													Button("Hide Spec", systemImage: "eye.slash") {
														hide(line.property.key, in: saved)
													}
												}
											}
										if line.id != lines.last?.id { Divider() }
									}
								}
								// Lines the values up with the device names above.
								.padding(.horizontal, 12)
							}
						}
						if !specVisibility.showsAdvanced, hiddenCount > 0 {
							Button("\(hiddenCount) more differences in Advanced") { $specVisibility.showsAdvanced.wrappedValue = true }
								.frame(maxWidth: .infinity)
						} else if filtered.isEmpty, !matching.isEmpty, tokens.isEmpty {
							Text("All matching specs are hidden by your custom spec settings.")
								.font(.subheadline)
								.foregroundStyle(.secondary)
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
		.sheet(isPresented: $isSharing) {
			ShareCardSheet(title: devices.map(\.name).joined(separator: " vs ")) { style, _ in
				CompareShareCard(devices: devices, style: style, catalogue: catalogue, formatter: formatter, hiddenSpecs: hiddenKeys)
			}
			.shareCardZoom("compare.share", in: sheets)
		}
	}

	/// The properties hidden in this comparison that its devices have, in the app's order.
	private func hiddenProperties(in lines: [Line], hiddenKeys: Set<String>) -> [Property] {
		var seen = Set<String>()
		return lines.map(\.property).filter { hiddenKeys.contains($0.key) && seen.insert($0.key).inserted }
	}

	/// Always reachable while anything is hidden, so a comparison is never left empty with no way back.
	private func hiddenSpecsMenu(_ properties: [Property], saved: [SavedComparison]) -> some View {
		Menu {
			ForEach(properties) { property in
				Button("Show \(property.label)", systemImage: "eye") {
					show([property.key], in: saved)
				}
			}
			Divider()
			Button("Show All Hidden Specs", systemImage: "eye") {
				show(nil, in: saved)
			}
		} label: {
			Label(properties.count == 1 ? "1 hidden spec" : "\(properties.count) hidden specs", systemImage: "eye.slash")
				.frame(maxWidth: .infinity)
		}
		.accessibilityLabel(properties.count == 1 ? "1 spec hidden in this comparison" : "\(properties.count) specs hidden in this comparison")
		.accessibilityHint("Shows them again")
	}

	/// Every saved copy changes together, as iCloud can leave two.
	private func hide(_ key: String, in saved: [SavedComparison]) {
		for comparison in saved where !comparison.hiddenSpecs.contains(key) {
			comparison.hiddenSpecs.append(key)
		}
		try? context.save()
	}

	/// With no keys, brings back everything hidden in this comparison.
	private func show(_ keys: [String]?, in saved: [SavedComparison]) {
		for comparison in saved {
			comparison.hiddenSpecs = keys.map { keys in comparison.hiddenSpecs.filter { !keys.contains($0) } } ?? []
		}
		try? context.save()
	}

	private func deviceHeader(_ devices: [Device]) -> some View {
		HStack(alignment: .top, spacing: 12) {
			ForEach(devices) { device in
				VStack(alignment: .leading, spacing: 4) {
					RouteLink(route: .device(device.id)) {
						Text(device.name).font(.headline).multilineTextAlignment(.leading)
					}
					.buttonStyle(.plain)
					Button("Remove", systemImage: "xmark.circle.fill") { browser.toggleCompared(device) }
						.labelStyle(.iconOnly)
						.buttonStyle(.plain)
						.foregroundStyle(.secondary)
						.accessibilityLabel("Remove \(device.name)")
				}
				.frame(maxWidth: .infinity, alignment: .leading)
			}
			VStack(spacing: 10) {
				SaveComparisonButton(
					category: category,
					deviceIDs: devices.map(\.id),
					namespace: sheets
				) { sheet = $0 }
				SavedComparisonsButton(
					sourceID: CompareSheet.savedHeaderSourceID,
					namespace: sheets
				) { sheet = $0 }
				Button("Share Card", systemImage: "square.and.arrow.up") {
					isSharing = true
				}
				.labelStyle(.iconOnly)
				.buttonStyle(.plain)
				.foregroundStyle(.secondary)
				.matchedTransitionSource(id: "compare.share", in: sheets)
				.help("Share a card of this comparison")
				.accessibilityLabel("Share a card of this comparison")
				ShareLink(item: DeepLink.compare(devices.map(\.id)).url) {
					Label("Share Link", systemImage: "link")
				}
				.labelStyle(.iconOnly)
				.buttonStyle(.plain)
				.foregroundStyle(.secondary)
				.help("Share a link to this comparison")
				.accessibilityLabel("Share a link to this comparison")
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
			ForEach(catalogue.devices(in: category).filter { !browser.isCompared($0) }) { device in
				Button(device.name) { browser.toggleCompared(device) }
			}
		}
	}
}

extension JSONValue: CustomStringConvertible {
	nonisolated var description: String {
		switch self {
			case .null: "null"
			case let .bool(value): String(value)
			case let .number(value): String(value)
			case let .string(value): value
			case let .array(values): values.map(\.description).joined(separator: ",")
			case let .object(values): values.sorted { $0.key < $1.key }.map { "\($0.key):\($0.value)" }.joined(separator: ",")
		}
	}
}
