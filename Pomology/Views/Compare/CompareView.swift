import Defaults
import SwiftData
import SwiftUI

/// One spec lined up across the chosen devices.
private struct CompareLine: Identifiable {
	let id: String
	let label: String
	let property: Property
	let rows: [SpecRow?]
	/// Worked out once, as typing in the search would otherwise redo it for every line.
	let isDifferent: Bool

	init(id: String, label: String, property: Property, rows: [SpecRow?]) {
		self.id = id
		self.label = label
		self.property = property
		self.rows = rows
		isDifferent = Self.differ(rows)
	}

	/// Unknown isn't a difference. Two known values, or only some devices having a spec, can be.
	private static func differ(_ rows: [SpecRow?]) -> Bool {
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

struct CompareView: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Query private var comparisons: [SavedComparison]
	@Namespace private var sheets
	@State private var sheet: CompareSheet?
	let category: DeviceCategory

	var body: some View {
		let devices = browser.comparedIDs(for: category).compactMap(catalogue.device)
		Group {
			if devices.count < 2 {
				CompareEmptyView(category: category, devices: devices, namespace: sheets) { sheet = $0 }
			} else {
				// Lined up here, so typing in the search doesn't line them up again.
				CompareContentView(
					category: category,
					devices: devices,
					everything: lines(for: devices),
					comparisons: comparisons,
					namespace: sheets,
					sheet: $sheet
				)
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

	private func lines(for devices: [Device]) -> [CompareLine] {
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
			return CompareLine(id: id, label: label, property: sample.property, rows: devices.map { catalogue.row(id, for: $0) })
		}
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
}

private struct CompareEmptyView: View {
	let category: DeviceCategory
	let devices: [Device]
	let namespace: Namespace.ID
	let openSheet: (CompareSheet) -> Void

	private var descriptionText: String {
		devices.isEmpty
			? "Choose two or three devices to see what's different."
			: "Choose one more to compare with \(devices[0].name)."
	}

	var body: some View {
		ContentUnavailableView {
			Label("Compare Devices", systemImage: "square.split.2x1")
		} description: {
			Text(descriptionText)
		} actions: {
			CompareAddMenu(category: category).buttonStyle(.borderedProminent)
			SavedComparisonsButton(
				sourceID: CompareSheet.savedEmptySourceID,
				namespace: namespace,
				isProminent: true,
				open: openSheet
			)
		}
	}
}

private struct CompareContentView: View {
	private struct PreparedData {
		let saved: [SavedComparison]
		let hiddenKeys: Set<String>
		let hiddenList: [Property]
		let matchingCount: Int
		let hiddenCount: Int
		let formatter: SpecFormatter
		let compareSearch: String
		let hasSearchTokens: Bool
		let sections: [(section: PropertySection, lines: [CompareLine])]

		var filteredIsEmpty: Bool { sections.isEmpty }
	}

	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Environment(\.modelContext) private var context
	@Default(.units) private var units
	@SpecVisibilitySetting private var specVisibility
	@Default(.differencesOnly) private var differencesOnly
	@State private var isSharing = false
	let category: DeviceCategory
	let devices: [Device]
	/// Every spec the devices have, lined up.
	let everything: [CompareLine]
	let comparisons: [SavedComparison]
	let namespace: Namespace.ID
	@Binding var sheet: CompareSheet?

	var body: some View {
		let data = preparedData()
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 26, pinnedViews: .sectionHeaders) {
				Section {
					if !data.hiddenList.isEmpty {
						CompareHiddenSpecsMenu(properties: data.hiddenList) { keys in
							show(keys, in: data.saved)
						}
					}
					if data.hasSearchTokens, data.filteredIsEmpty {
						ContentUnavailableView.search(text: data.compareSearch)
							.padding(.top, 24)
					} else {
						if !data.hasSearchTokens { ComparePerformance(devices: devices) }
						ForEach(data.sections, id: \.section.id) { entry in
							CompareSectionView(
								section: entry.section,
								lines: entry.lines,
								devices: devices,
								canHide: !data.saved.isEmpty
							) { key in
								hide(key, in: data.saved)
							}
						}
						if specVisibility.mode != .advanced, data.hiddenCount > 0 {
							Button("\(data.hiddenCount) more differences in Advanced") {
								specVisibility.mode = .advanced
							}
							.frame(maxWidth: .infinity)
						} else if data.filteredIsEmpty, data.matchingCount > 0, !data.hasSearchTokens {
							Text("All matching specs are hidden by your custom spec settings.")
								.font(.subheadline)
								.foregroundStyle(.secondary)
								.frame(maxWidth: .infinity)
						}
					}
				} header: {
					CompareDeviceHeader(
						category: category,
						devices: devices,
						namespace: namespace,
						onOpenSheet: { sheet = $0 },
						onShareCard: { isSharing = true }
					)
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
				CompareShareCard(
					devices: devices,
					style: style,
					catalogue: catalogue,
					formatter: data.formatter,
					hiddenSpecs: data.hiddenKeys
				)
			}
		}
	}

	private func preparedData() -> PreparedData {
		// Only a saved comparison hides specs, and changing the devices makes it a different comparison, so everything shows again.
		let saved = comparisons.filter { $0.matches(devices.map(\.id), in: category) }
		let hiddenKeys = Set(saved.flatMap(\.hiddenSpecs))
		let all = everything.filter { !hiddenKeys.contains($0.property.key) }
		let hiddenList = hiddenProperties(in: everything, hiddenKeys: hiddenKeys)
		let matching = differencesOnly ? all.filter(\.isDifferent) : all
		let visible = matching.filter { specVisibility.isVisible($0.property) }
		let hiddenCount = all.filter {
			$0.isDifferent && !specVisibility.isVisible($0.property) && !specVisibility.isExplicitlyHidden($0.property)
		}.count
		let formatter = SpecFormatter(units: units, catalogue: catalogue)
		let sectionTitles = Dictionary(uniqueKeysWithValues: catalogue.sections.map { ($0.id, $0.title) })
		let compareSearch = browser.compareSearch(for: category)
		let trimmedSearch = compareSearch.trimmingCharacters(in: .whitespacesAndNewlines)
		let filtered = FuzzyTextSearch.filter(visible, query: trimmedSearch) { line in
			let values = line.rows.map { formatter.plain($0) }
			return [line.label, sectionTitles[line.property.section] ?? ""] + values
		}
		let sections = specVisibility.orderedSections(from: catalogue.sections).compactMap { section -> (section: PropertySection, lines: [CompareLine])? in
			let sectionLines = filtered.filter { $0.property.section == section.id }
			return sectionLines.isEmpty ? nil : (section, sectionLines)
		}
		return PreparedData(
			saved: saved,
			hiddenKeys: hiddenKeys,
			hiddenList: hiddenList,
			matchingCount: matching.count,
			hiddenCount: hiddenCount,
			formatter: formatter,
			compareSearch: compareSearch,
			hasSearchTokens: !trimmedSearch.isEmpty,
			sections: sections
		)
	}

	/// The properties hidden in this comparison that its devices have, in the app's order.
	private func hiddenProperties(in lines: [CompareLine], hiddenKeys: Set<String>) -> [Property] {
		var seen = Set<String>()
		return lines.map(\.property).filter { hiddenKeys.contains($0.key) && seen.insert($0.key).inserted }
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
}

private struct CompareSectionView: View {
	let section: PropertySection
	let lines: [CompareLine]
	let devices: [Device]
	let canHide: Bool
	let onHide: (String) -> Void

	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			Label(section.title, systemImage: section.symbol)
				.font(.title3.bold())
				.accessibilityAddTraits(.isHeader)
			ForEach(lines) { line in
				CompareLineView(line: line, devices: devices)
					.contextMenu {
						if canHide {
							Button("Hide Spec", systemImage: "eye.slash") {
								onHide(line.property.key)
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

/// Always reachable while anything is hidden, so a comparison is never left empty with no way back.
private struct CompareHiddenSpecsMenu: View {
	let properties: [Property]
	let onShow: ([String]?) -> Void

	private var labelTitle: String {
		properties.count == 1 ? "1 hidden spec" : "\(properties.count) hidden specs"
	}

	private var accessibilityTitle: String {
		properties.count == 1
			? "1 spec hidden in this comparison"
			: "\(properties.count) specs hidden in this comparison"
	}

	var body: some View {
		Menu {
			ForEach(properties) { property in
				Button("Show \(property.label)", systemImage: "eye") {
					onShow([property.key])
				}
			}
			Divider()
			Button("Show All Hidden Specs", systemImage: "eye") {
				onShow(nil)
			}
		} label: {
			Label(labelTitle, systemImage: "eye.slash")
				.frame(maxWidth: .infinity)
		}
		.accessibilityLabel(accessibilityTitle)
		.accessibilityHint("Shows them again")
	}
}

private struct CompareDeviceHeader: View {
	@Environment(Browser.self) private var browser
	let category: DeviceCategory
	let devices: [Device]
	let namespace: Namespace.ID
	let onOpenSheet: (CompareSheet) -> Void
	let onShareCard: () -> Void

	var body: some View {
		HStack(alignment: .top, spacing: 12) {
			ForEach(devices) { device in
				VStack(alignment: .leading, spacing: 4) {
					RouteLink(route: .device(device.id)) {
						HStack(alignment: .firstTextBaseline, spacing: 4) {
							Text(device.name).font(.headline).multilineTextAlignment(.leading)
							Image(systemName: "chevron.right")
								.font(.caption2.weight(.semibold))
								.foregroundStyle(.tertiary)
								.accessibilityHidden(true)
						}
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
					namespace: namespace,
					open: onOpenSheet
				)
				SavedComparisonsButton(
					sourceID: CompareSheet.savedHeaderSourceID,
					namespace: namespace,
					open: onOpenSheet
				)
				Button("Share Card", systemImage: "square.and.arrow.up", action: onShareCard)
					.labelStyle(.iconOnly)
					.buttonStyle(.plain)
					.foregroundStyle(.secondary)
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
}

private struct CompareLineView: View {
	@Environment(\.catalogue) private var catalogue
	@Default(.units) private var units
	@Default(.highlightsBetter) private var highlightsBetter
	let line: CompareLine
	let devices: [Device]

	var body: some View {
		let formatter = SpecFormatter(units: units, catalogue: catalogue)
		let best = highlightsBetter ? line.best : []
		let pairs = Array(zip(devices, line.rows).enumerated())
		VStack(alignment: .leading, spacing: 4) {
			Text(line.label).font(.caption).foregroundStyle(.secondary)
			HStack(alignment: .top, spacing: 12) {
				ForEach(pairs, id: \.offset) { index, pair in
					let isBest = best.contains(index)
					let isKnown = pair.1?.isKnown == true
					let accessibilityText = "\(pair.0.name), \(line.label): \(formatter.plain(pair.1))\(isBest ? ", better" : "")"
					HStack(alignment: .firstTextBaseline, spacing: 4) {
						// A symbol as well as weight, so it doesn't rely on colour.
						if isBest {
							Image(systemName: "checkmark.circle.fill")
								.imageScale(.small)
								.foregroundStyle(.green)
						}
						formatter.text(pair.1)
							.fontWeight(isBest ? .semibold : .regular)
							.foregroundStyle(isKnown ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					.accessibilityElement(children: .ignore)
					.accessibilityLabel(accessibilityText)
				}
			}
		}
		.padding(.vertical, 2)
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
