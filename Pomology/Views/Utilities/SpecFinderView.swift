import Defaults
import SwiftUI

/// Set the specs a device needs, such as under 200 g, 120 Hz and USB-C, and see the devices that have them.
struct SpecFinderView: View {
	@Environment(\.catalogue) private var catalogue
	@Default(.units) private var units
	@Default(.combineVariants) private var combineVariants
	@Namespace private var transition
	@State private var index: SpecFinderIndex?
	@State private var kind: DeviceCategory?
	@State private var requirements: [SpecRequirement] = []
	@State private var isAdding = false

	private static let addSourceID = "specFinder.add"

	var body: some View {
		Group {
			if let index {
				content(index)
			} else {
				ProgressView()
					.frame(maxWidth: .infinity, maxHeight: .infinity)
			}
		}
		.task {
			guard index == nil else { return }
			let catalogue = catalogue
			index = await Task.detached {
				SpecFinderIndex(catalogue: catalogue)
			}.value
		}
	}

	private func content(_ index: SpecFinderIndex) -> some View {
		let candidates = kind.map { catalogue.devices(in: $0) } ?? catalogue.devices
		let matches = index.devices(from: candidates, meeting: requirements, units: units)
		let entries = DeviceEntry.rows(
			for: matches,
			combine: combineVariants,
			currentDeviceID: catalogue.currentDevice?.id
		)
		return List {
			SpecFinderKindSection(kind: $kind, kinds: kinds(in: index))

			SpecFinderSpecsSection(
				index: index,
				requirements: $requirements,
				units: units,
				addSourceID: Self.addSourceID,
				transition: transition,
				remove: remove
			) {
				isAdding = true
			}

			SpecFinderResultsSection(
				hasRequirements: !requirements.isEmpty,
				matchCount: matches.count,
				entries: entries
			)
		}
		.animation(.snappy, value: requirements)
		.onChange(of: kind) { _, new in
			guard let new else { return }
			requirements.removeAll { requirement in
				!(index.categories[requirement.key]?.contains(new.rawValue) ?? false)
			}
		}
		.sheet(isPresented: $isAdding) {
			SpecPickerSheet(
				sections: catalogue.sections,
				properties: available(in: index)
			) { property in
				requirements.append(SpecRequirement(property: property))
			}
			.hidesTabBar()
			#if canImport(UIKit)
				.navigationTransition(.zoom(sourceID: Self.addSourceID, in: transition))
			#endif
		}
	}

	/// The kinds of device that have at least one spec to filter by, in the usual order.
	private func kinds(in index: SpecFinderIndex) -> [DeviceCategory] {
		let present = Set(index.categories.values.flatMap(\.self))
		return DeviceCategory.allCases.filter { present.contains($0.rawValue) }
	}

	/// The specs that can still be added: ones the chosen kind has, and not already on the list.
	private func available(in index: SpecFinderIndex) -> [Property] {
		let added = Set(requirements.map(\.key))
		return index.properties.filter { property in
			guard !added.contains(property.key) else { return false }
			guard let kind else { return true }
			return index.categories[property.key]?.contains(kind.rawValue) ?? false
		}
	}

	private func remove(_ requirement: SpecRequirement) {
		requirements.removeAll { $0.id == requirement.id }
	}
}

private struct SpecFinderKindSection: View {
	@Binding var kind: DeviceCategory?
	let kinds: [DeviceCategory]

	var body: some View {
		Section {
			Picker("Kind", selection: $kind) {
				Text("Any")
					.tag(DeviceCategory?.none)
				ForEach(kinds) { category in
					Label(category.title, systemImage: category.symbol)
						.tag(DeviceCategory?.some(category))
				}
			}
		} footer: {
			Text("Specs that the kind doesn't have are taken off the list.")
		}
	}
}

private struct SpecFinderSpecsSection: View {
	let index: SpecFinderIndex
	@Binding var requirements: [SpecRequirement]
	let units: UnitSystem
	let addSourceID: String
	let transition: Namespace.ID
	let remove: (SpecRequirement) -> Void
	let add: () -> Void

	var body: some View {
		Section("Specs") {
			ForEach($requirements) { $requirement in
				if let property = index.properties.first(where: { $0.key == requirement.key }),
				   let input = index.input(for: property)
				{
					SpecRequirementRow(
						requirement: $requirement,
						property: property,
						input: input,
						choices: index.choices[property.key] ?? [],
						units: units
					) {
						remove(requirement)
					}
				}
			}
			.onDelete { offsets in
				requirements.remove(atOffsets: offsets)
			}

			addButton
		}
	}

	@ViewBuilder private var addButton: some View {
		let button = Button(action: add) {
			Label("Add Spec", systemImage: "plus.circle")
		}
		.accessibilityLabel("Add a spec")
		.accessibilityHint("Choose a spec to filter the devices by.")
		#if canImport(UIKit)
			button.matchedTransitionSource(id: addSourceID, in: transition)
		#else
			button
		#endif
	}
}

private struct SpecFinderResultsSection: View {
	let hasRequirements: Bool
	let matchCount: Int
	let entries: [DeviceEntry]

	var body: some View {
		if !hasRequirements {
			Section {
				UtilityPrompt(
					title: "Add a Spec",
					symbol: UtilityKind.specFinder.symbol,
					message: "Add the specs you need, such as weight or refresh rate, and the list narrows to the devices that have them."
				)
			}
		} else if entries.isEmpty {
			Section {
				UtilityPrompt(
					title: "No Devices",
					symbol: "questionmark.circle",
					message: "No device in the catalogue meets every spec. Try loosening one."
				)
			}
		} else {
			Section {
				ForEach(entries) { entry in
					DeviceListRow(entry: entry)
				}
			} header: {
				Text(matchCount == 1 ? "1 Device" : "\(matchCount) Devices")
			} footer: {
				Text("A device is shown when at least one of its models meets every spec.")
			}
		}
	}
}

/// One spec on the Spec Finder's list, with the limit a device has to meet.
private struct SpecRequirementRow: View {
	@Binding var requirement: SpecRequirement
	let property: Property
	let input: SpecFinderIndex.Input
	let choices: [String]
	let units: UnitSystem
	let remove: () -> Void

	private var unit: String? {
		SpecFinderIndex.unit(for: property, units: units)
	}

	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			HStack {
				Text(property.label)
					.font(.headline)
				Spacer(minLength: 0)
				Button(role: .destructive, action: remove) {
					Label("Remove", systemImage: "xmark.circle.fill")
				}
				.labelStyle(.iconOnly)
				.buttonStyle(.borderless)
				.foregroundStyle(.secondary)
				.accessibilityLabel("Remove \(property.label)")
			}
			editor
		}
		.padding(.vertical, 4)
	}

	@ViewBuilder private var editor: some View {
		switch input {
			case .number, .year:
				HStack(spacing: 8) {
					Picker("Comparison", selection: $requirement.comparison) {
						ForEach(SpecRequirement.Comparison.allCases) { comparison in
							Text(title(for: comparison))
								.tag(comparison)
						}
					}
					.labelsHidden()
					.fixedSize()
					.accessibilityLabel("\(property.label) comparison")

					if property.type == .money, let unit {
						Text(unit)
							.foregroundStyle(.secondary)
					}
					TextField(input == .year ? "Year" : "Any", value: $requirement.number, format: .number.grouping(.never))
						.multilineTextAlignment(.trailing)
						.fontDesign(.monospaced)
					#if os(iOS)
						.keyboardType(input == .year ? .numberPad : .decimalPad)
					#endif
						.accessibilityLabel("\(property.label) limit")
					if property.type != .money, let unit {
						Text(unit)
							.foregroundStyle(.secondary)
					}
				}
			case .flag:
				Picker(property.label, selection: $requirement.flag) {
					Text("Yes")
						.tag(true)
					Text("No")
						.tag(false)
				}
				.pickerStyle(.segmented)
				.labelsHidden()
				.accessibilityLabel("\(property.label) needed")
			case .pick:
				Picker("Value", selection: $requirement.text) {
					Text("Any")
						.tag("")
					ForEach(choices, id: \.self) { choice in
						Text(CatalogueTranslation.text(choice))
							.tag(choice)
					}
				}
				.accessibilityLabel("\(property.label) value")
			case .text:
				TextField("Includes", text: $requirement.text)
					.autocorrectionDisabled()
				#if os(iOS)
					.textInputAutocapitalization(.never)
				#endif
					.accessibilityLabel("\(property.label) includes")
		}
	}

	private func title(for comparison: SpecRequirement.Comparison) -> String {
		guard input == .year else { return comparison.title }
		return switch comparison {
			case .atLeast: "From"
			case .atMost: "Up to"
		}
	}
}

/// The list of specs to add to the Spec Finder, grouped by section and searchable.
private struct SpecPickerSheet: View {
	@Environment(\.dismiss) private var dismiss
	@State private var search = ""
	let sections: [PropertySection]
	let properties: [Property]
	let pick: (Property) -> Void

	private var groups: [(section: PropertySection, properties: [Property])] {
		let matching = FuzzyTextSearch.filter(properties, query: search) { [$0.label, $0.help ?? ""] }
		return sections.compactMap { section in
			let inSection = matching.filter { $0.section == section.id }
			return inSection.isEmpty ? nil : (section, inSection)
		}
	}

	var body: some View {
		NavigationStack {
			listContent
				.searchable(text: $search, prompt: Text("Spec name"))
				.navigationTitle("Add a Spec")
			#if os(iOS)
				.navigationBarTitleDisplayMode(.inline)
			#endif
				.toolbar {
					ToolbarItem(placement: .cancellationAction) {
						Button(role: .cancel) {
							dismiss()
						}
					}
				}
		}
		#if os(macOS)
		.frame(minWidth: 440, minHeight: 560)
		#endif
	}

	private var listContent: some View {
		let groups = groups
		return List {
			ForEach(groups, id: \.section.id) { group in
				Section {
					ForEach(group.properties) { property in
						propertyRow(property)
					}
				} header: {
					Label(group.section.title, systemImage: group.section.symbol)
				}
			}
		}
		.overlay {
			if groups.isEmpty {
				ContentUnavailableView.search(text: search)
			}
		}
	}

	private func propertyRow(_ property: Property) -> some View {
		Button {
			pick(property)
			dismiss()
		} label: {
			VStack(alignment: .leading, spacing: 2) {
				Text(property.label)
				if let help = property.help {
					Text(help)
						.font(.caption)
						.foregroundStyle(.secondary)
						.lineLimit(2)
				}
			}
			.frame(maxWidth: .infinity, alignment: .leading)
			.contentShape(.rect)
		}
		.buttonStyle(.plain)
		.accessibilityLabel("Add \(property.label)")
	}
}
