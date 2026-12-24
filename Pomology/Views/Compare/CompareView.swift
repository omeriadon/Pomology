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
		return Set(rows.compactMap(\.self).filter(\.isKnown).map(\.identity)).count > 1
	}

	/// Every spec any of the devices has, in the app's order.
	static func lines(for devices: [Device], in catalogue: Catalogue) -> [CompareLine] {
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
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(\.catalogue) private var catalogue
	@Environment(Browser.self) private var browser
	@Query private var comparisons: [SavedComparison]
	/// For ⌘S. The toolbar's save button opens its own.
	@State private var isSaving = false
	let category: DeviceCategory

	var body: some View {
		let devices = browser.comparedIDs(for: category).compactMap(catalogue.device)
		ZStack {
			if devices.isEmpty {
				CompareEmptyView(category: category)
					.transition(.blurOpacity)
			} else {
				// Lined up here, so typing in the search doesn't line them up again.
				CompareContentView(
					category: category,
					devices: devices,
					everything: CompareLine.lines(for: devices, in: catalogue),
					comparisons: comparisons
				)
				.transition(.blurOpacity)
			}
		}
		.animation(reduceMotion ? nil : .smooth(duration: 0.28), value: devices.map(\.id))
		.sheet(isPresented: $isSaving) {
			NavigationStack {
				SaveComparisonSheet(category: category, devices: devices)
			}
			.presentationDetents([.fraction(0.5)])
			.hidesTabBar()
		}
		// ⌘S in the menu bar, for the same comparison as the save button.
		.focusedSceneValue(\.saveComparison, devices.count >= 2 ? SaveComparisonCommand(
			isSaved: comparisons.contains { $0.matches(devices.map(\.id), in: category) },
			perform: { isSaving = true }
		) : nil)
	}
}

private struct CompareEmptyView: View {
	let category: DeviceCategory

	var body: some View {
		ContentUnavailableView {
			Label("Compare Devices", systemImage: "square.split.2x1")
		} description: {
			Text("Choose two or three devices to see what's different.")
		} actions: {
			CompareAddMenu(category: category).buttonStyle(.borderedProminent)
			SavedComparisonsButton()
		}
	}
}

private struct CompareContentView: View {
	private struct PreparedData {
		let saved: [SavedComparison]
		let hiddenList: [Property]
		let hiddenCount: Int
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
	let category: DeviceCategory
	let devices: [Device]
	/// Every spec the devices have, lined up.
	let everything: [CompareLine]
	let comparisons: [SavedComparison]

	var body: some View {
		let data = preparedData()
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 26, pinnedViews: .sectionHeaders) {
				Section {
					// With one device, the empty column in the header adds the second.
					if devices.count > 1, devices.count < Browser.maximumCompared {
						CompareAddMenu(category: category)
							.buttonStyle(.bordered)
							.frame(maxWidth: .infinity)
							.transition(.blurOpacity)
					}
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
						}
					}
				} header: {
					CompareDeviceHeader(category: category, devices: devices)
				}
			}
			.padding(.horizontal)
			.padding(.bottom)
			.frame(maxWidth: 980)
			.frame(maxWidth: .infinity)
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
	}

	private func preparedData() -> PreparedData {
		// Only a saved comparison hides specs, and changing the devices makes it a different comparison, so everything shows again.
		let saved = comparisons.filter { $0.matches(devices.map(\.id), in: category) }
		let hiddenKeys = Set(saved.flatMap(\.hiddenSpecs))
		let all = everything.filter { !hiddenKeys.contains($0.property.key) }
		let hiddenList = hiddenProperties(in: everything, hiddenKeys: hiddenKeys)
		let matching = differencesOnly && devices.count > 1 ? all.filter(\.isDifferent) : all
		let visible = matching.filter { specVisibility.isVisible($0.property) }
		let hiddenCount = all.filter {
			$0.isDifferent && !specVisibility.isVisible($0.property) && !Benchmark.includes($0.property)
		}.count
		let formatter = SpecFormatter(units: units, catalogue: catalogue)
		let sectionTitles = Dictionary(uniqueKeysWithValues: catalogue.sections.map { ($0.id, $0.title) })
		let compareSearch = browser.compareSearch(for: category)
		let trimmedSearch = compareSearch.trimmingCharacters(in: .whitespacesAndNewlines)
		// ComparePerformance shows the benchmarks, except in a search.
		let listed = trimmedSearch.isEmpty ? visible.filter { !Benchmark.includes($0.property) } : visible
		let filtered = FuzzyTextSearch.filter(listed, query: trimmedSearch) { line in
			let values = line.rows.map { formatter.plain($0) }
			return [line.label, sectionTitles[line.property.section] ?? ""] + values
		}
		let sections = catalogue.sections.compactMap { section -> (section: PropertySection, lines: [CompareLine])? in
			let sectionLines = filtered.filter { $0.property.section == section.id }
			return sectionLines.isEmpty ? nil : (section, sectionLines)
		}
		return PreparedData(
			saved: saved,
			hiddenList: hiddenList,
			hiddenCount: hiddenCount,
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
			Label(section.title(for: devices), systemImage: section.symbol)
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
		properties.count == 1 ? String(localized: "1 hidden spec") : String(localized: "\(properties.count) hidden specs")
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
	let category: DeviceCategory
	let devices: [Device]

	var body: some View {
		HStack(alignment: .top, spacing: 12) {
			ForEach(devices) { device in
				CompareDeviceColumn(device: device)
					.transition(.blurOpacity)
			}
			if devices.count == 1 {
				CompareAddColumn(category: category)
					.transition(.blurOpacity)
			}
		}
		.fixedSize(horizontal: false, vertical: true)
		.padding(12)
		.glassEffect(in: .rect(cornerRadius: 18))
		.padding(.top, 8)
	}
}

private struct CompareDeviceColumn: View {
	@Environment(Browser.self) private var browser
	let device: Device

	var body: some View {
		VStack(alignment: .leading, spacing: 6) {
			HStack(alignment: .top, spacing: 0) {
				RouteLink(route: .device(device.id)) {
					DeviceArt(device: device)
						.frame(width: 44, height: 44)
						.contentShape(.rect)
				}
				.accessibilityHidden(true)
				Spacer(minLength: 0)
				Button("Remove \(device.name)", systemImage: "xmark") { browser.toggleCompared(device) }
					.labelStyle(.iconOnly)
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
					.frame(width: 32, height: 32, alignment: .topTrailing)
					.contentShape(.rect)
					.buttonStyle(.plain)
			}
			RouteLink(route: .device(device.id)) {
				Text(device.name)
					.font(.subheadline.weight(.semibold))
					.multilineTextAlignment(.leading)
					.contentShape(.rect)
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}

/// Holds the second device's place, so taking one away leaves the page as it was.
private struct CompareAddColumn: View {
	let category: DeviceCategory

	var body: some View {
		CompareAddMenu(category: category)
			.font(.subheadline.weight(.semibold))
			.frame(maxWidth: .infinity, maxHeight: .infinity)
			.contentShape(.rect)
			.buttonStyle(.plain)
			.foregroundStyle(.secondary)
			.background {
				RoundedRectangle(cornerRadius: 10, style: .continuous)
					.strokeBorder(.tertiary, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
			}
	}
}

private struct CompareLineView: View {
	@Environment(\.catalogue) private var catalogue
	@Default(.units) private var units
	let line: CompareLine
	let devices: [Device]

	var body: some View {
		let formatter = SpecFormatter(units: units, catalogue: catalogue)
		let best = line.best
		let pairs = Array(zip(devices, line.rows).enumerated())
		VStack(alignment: .leading, spacing: 4) {
			Text(line.label).font(.caption).foregroundStyle(.secondary)
			HStack(alignment: .top, spacing: 12) {
				ForEach(pairs, id: \.element.0.id) { index, pair in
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
				if devices.count == 1 { CompareEmptyColumn() }
			}
		}
		.padding(.vertical, 2)
	}
}

/// Keeps a lone device's values under its name, beside the empty column in the header.
struct CompareEmptyColumn: View {
	var body: some View {
		Color.clear
			.frame(maxWidth: .infinity, maxHeight: 0)
			.accessibilityHidden(true)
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

#if DEBUG
	private struct ComparePreview: View {
		@Environment(\.catalogue) private var catalogue
		@State private var browser = Browser()
		let category: DeviceCategory
		let ids: [String]

		var body: some View {
			let devices = ids.compactMap(catalogue.device)
			NavigationStack {
				CompareContentView(
					category: category,
					devices: devices,
					everything: CompareLine.lines(for: devices, in: catalogue),
					comparisons: []
				)
				.toolbarTitleView("Compare")
				.toolbar { CompareButtons(category: category) }
			}
			.windowStyle()
			.environment(browser)
			.modelContainer(for: SavedComparison.self, inMemory: true)
		}
	}

	#Preview("Phone, two", traits: .fixedLayout(width: 393, height: 852)) {
		ComparePreview(category: .iphone, ids: ["iphone-18-pro", "iphone-air"]).preferredColorScheme(.light)
	}

	#Preview("Phone, one, dark", traits: .fixedLayout(width: 393, height: 852)) {
		ComparePreview(category: .iphone, ids: ["iphone-18-pro"]).preferredColorScheme(.dark)
	}

	#Preview("Phone, three, dark", traits: .fixedLayout(width: 393, height: 852)) {
		ComparePreview(
			category: .mac,
			ids: ["macbook-pro-16-inch-proled-xdr-m5-max", "macbook-air-13-inch-m5", "macbook-neo"]
		).preferredColorScheme(.dark)
	}

	#Preview("Mac, two", traits: .fixedLayout(width: 1100, height: 800)) {
		ComparePreview(category: .mac, ids: ["macbook-air-13-inch-m5", "macbook-neo"]).preferredColorScheme(.light)
	}
#endif
