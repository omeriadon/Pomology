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
			Section {
				Picker("Kind", selection: $kind) {
					Text("Any")
						.tag(DeviceCategory?.none)
					ForEach(kinds(in: index)) { category in
						Label(category.title, systemImage: category.symbol)
							.tag(DeviceCategory?.some(category))
					}
				}
			} footer: {
				Text("Specs that the kind doesn't have are taken off the list.")
			}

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

			if requirements.isEmpty {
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
					Text(matches.count == 1 ? "1 Device" : "\(matches.count) Devices")
				} footer: {
					Text("A device is shown when at least one of its models meets every spec.")
				}
			}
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

	@ViewBuilder private var addButton: some View {
		let button = Button {
			isAdding = true
		} label: {
			Label("Add Spec", systemImage: "plus.circle")
		}
		.accessibilityLabel("Add a spec")
		.accessibilityHint("Choose a spec to filter the devices by.")
		#if canImport(UIKit)
			button.matchedTransitionSource(id: Self.addSourceID, in: transition)
		#else
			button
		#endif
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
						Text(choice)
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
		let query = search.trimmingCharacters(in: .whitespaces)
		let matching = query.isEmpty
			? properties
			: properties.filter { $0.label.localizedStandardContains(query) }
		return sections.compactMap { section in
			let inSection = matching.filter { $0.section == section.id }
			return inSection.isEmpty ? nil : (section, inSection)
		}
	}

	var body: some View {
		NavigationStack {
			List {
				ForEach(groups, id: \.section.id) { group in
					Section {
						ForEach(group.properties) { property in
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
}
