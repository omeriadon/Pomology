import Defaults
import SwiftUI

/// Browse every Apple hardware finish grouped by shade, and see which devices came in it.
struct ColourBrowserView: View {
	@Environment(\.catalogue) private var catalogue
	@Default(.combineVariants) private var combineVariants
	@State private var index: ColourBrowserIndex?
	@State private var selectedShade: ShadeFamily?
	@State private var selectedCategories: Set<DeviceCategory> = []
	@State private var search = ""

	var body: some View {
		Group {
			if let index {
				content(index)
			} else {
				ProgressView()
					.frame(maxWidth: .infinity, maxHeight: .infinity)
			}
		}
		.task(id: catalogue.devices.count) {
			let catalogue = catalogue
			index = await Task.detached {
				ColourBrowserIndex(catalogue: catalogue)
			}.value
		}
	}

	private func content(_ index: ColourBrowserIndex) -> some View {
		let availableShades = index.availableShades(for: selectedCategories)
		let sections = index.sections(shade: selectedShade, categories: selectedCategories, query: search)
		let totalVisibleFinishes = sections.reduce(0) { $0 + $1.finishes.count }

		return ColourBrowserList(
			availableShades: availableShades,
			sections: sections,
			combineVariants: combineVariants,
			currentDeviceID: catalogue.currentDevice?.id,
			totalVisibleFinishes: totalVisibleFinishes,
			selectedShade: $selectedShade
		)
		.animation(.snappy, value: selectedShade)
		.animation(.snappy, value: selectedCategories)
		.onChange(of: selectedCategories) { _, newCategories in
			guard let selectedShade else { return }
			if !index.availableShades(for: newCategories).contains(selectedShade) {
				self.selectedShade = nil
			}
		}
		.overlay {
			if sections.isEmpty {
				ColourEmptyOverlay(
					search: search,
					hasFilters: selectedShade != nil || !selectedCategories.isEmpty
				) {
					selectedShade = nil
					selectedCategories = []
				}
			}
		}
		.searchable(text: $search, prompt: Text("Colour or device"))
		.commandsSearchFocus()
		.toolbar {
			ToolbarItem(placement: .primaryAction) {
				KindFilterMenu(
					heading: "Kind",
					kinds: index.categories,
					title: \.title,
					selection: $selectedCategories
				)
			}
		}
	}
}

/// Holds `expandedFinishes` separately so toggling one finish never re-runs `index.sections(...)` across all colours.
private struct ColourBrowserList: View {
	let availableShades: [ShadeFamily]
	let sections: [ShadeSection]
	let combineVariants: Bool
	let currentDeviceID: String?
	let totalVisibleFinishes: Int
	@Binding var selectedShade: ShadeFamily?
	@State private var expandedFinishes: Set<String> = []

	var body: some View {
		List {
			Section {
				ColourShadeFilterBar(shades: availableShades, selectedShade: $selectedShade)
			}
			.listRowBackground(Color.clear)
			.listRowSeparator(.hidden)
			.listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))

			ForEach(sections) { section in
				ColourShadeSection(
					section: section,
					combineVariants: combineVariants,
					currentDeviceID: currentDeviceID,
					totalVisibleFinishes: totalVisibleFinishes,
					expandedFinishes: expandedFinishes,
					toggle: toggle
				)
			}
		}
		.animation(.snappy, value: expandedFinishes)
	}

	private func toggle(_ id: String) {
		if expandedFinishes.contains(id) {
			expandedFinishes.remove(id)
		} else {
			expandedFinishes.insert(id)
		}
	}
}

private struct ColourShadeFilterBar: View {
	let shades: [ShadeFamily]
	@Binding var selectedShade: ShadeFamily?

	var body: some View {
		ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 8) {
				shadeChip("All", hex: nil, isSelected: selectedShade == nil) {
					selectedShade = nil
				}
				ForEach(shades) { shade in
					shadeChip(shade.title, hex: shade.representativeHex, isSelected: selectedShade == shade) {
						selectedShade = selectedShade == shade ? nil : shade
					}
				}
			}
			.padding(.horizontal, 16)
		}
	}

	private func shadeChip(
		_ title: String,
		hex: UInt32?,
		isSelected: Bool,
		action: @escaping () -> Void
	) -> some View {
		Button(action: action) {
			HStack(spacing: 6) {
				if let hex {
					SwatchDot(hex: hex, size: 10)
				}
				Text(title)
					.font(.subheadline.weight(.medium))
			}
			.padding(.horizontal, 12)
			.padding(.vertical, 7)
			.background(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.fill.tertiary), in: Capsule())
			.foregroundStyle(isSelected ? .white : .primary)
		}
		.buttonStyle(.plain)
		.accessibilityAddTraits(isSelected ? [.isSelected] : [])
	}
}

private struct ColourShadeSection: View {
	let section: ShadeSection
	let combineVariants: Bool
	let currentDeviceID: String?
	let totalVisibleFinishes: Int
	let expandedFinishes: Set<String>
	let toggle: (String) -> Void

	var body: some View {
		Section {
			ForEach(section.finishes) { finish in
				finishRows(finish)
			}
		} header: {
			HStack(spacing: 8) {
				SwatchDot(hex: section.shade.representativeHex, size: 11)
				Text(section.shade.title)
				Spacer(minLength: 0)
				Text("\(section.finishes.count)")
					.font(.subheadline.monospacedDigit())
					.foregroundStyle(.secondary)
			}
		}
	}

	@ViewBuilder private func finishRows(_ finish: FinishGroup) -> some View {
		let entries = DeviceEntry.rows(
			for: finish.devices,
			combine: combineVariants,
			currentDeviceID: currentDeviceID
		)
		let isExpanded = expandedFinishes.contains(finish.id)
			|| finish.matchesByDevice
			|| totalVisibleFinishes == 1

		FinishSwatchRow(
			finish: finish,
			deviceCount: entries.count,
			isExpanded: isExpanded
		) {
			toggle(finish.id)
		}

		if isExpanded {
			ForEach(entries) { entry in
				DeviceListRow(entry: entry)
					.padding(.leading, 12)
			}
		}
	}
}

private struct ColourEmptyOverlay: View {
	let search: String
	let hasFilters: Bool
	let clearFilters: () -> Void

	var body: some View {
		if !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
			ContentUnavailableView.search(text: search)
		} else {
			ContentUnavailableView {
				Label("No Colours", systemImage: UtilityKind.colourBrowser.symbol)
			} description: {
				Text("Nothing matches the current filters.")
			} actions: {
				if hasFilters {
					Button("Clear Filters", action: clearFilters)
				}
			}
		}
	}
}

private struct FinishSwatchRow: View {
	let finish: FinishGroup
	let deviceCount: Int
	let isExpanded: Bool
	let toggle: () -> Void

	private var countText: String {
		deviceCount == 1 ? "1 device" : "\(deviceCount) devices"
	}

	private var accessibilityLabelText: String {
		"\(finish.name), \(finish.swatch.hexString), \(countText)"
	}

	private var accessibilityValueText: String {
		isExpanded ? "Expanded" : "Collapsed"
	}

	private var chevronRotation: Angle {
		.degrees(isExpanded ? 90 : 0)
	}

	var body: some View {
		Button(action: toggle) {
			rowContent
		}
		.buttonStyle(.plain)
		.accessibilityElement(children: .ignore)
		.accessibilityLabel(accessibilityLabelText)
		.accessibilityValue(accessibilityValueText)
		.accessibilityHint("Shows the devices available in this finish.")
	}

	private var rowContent: some View {
		HStack(spacing: 14) {
			FinishFill(appearance: finish.appearance)
				.frame(width: 36, height: 36)
				.accessibilityHidden(true)
			details
			Spacer(minLength: 8)
			chevron
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.contentShape(.rect)
		.padding(.vertical, 2)
	}

	private var details: some View {
		VStack(alignment: .leading, spacing: 2) {
			Text(finish.name)
				.font(.headline)
				.lineLimit(2)
			HStack(spacing: 6) {
				Text(finish.swatch.hexString)
					.font(.caption.monospaced())
				Text("·")
				Text(countText)
					.font(.caption)
			}
			.foregroundStyle(.secondary)
		}
	}

	private var chevron: some View {
		Image(systemName: "chevron.right")
			.font(.footnote.weight(.semibold))
			.foregroundStyle(.tertiary)
			.rotationEffect(chevronRotation)
	}
}
