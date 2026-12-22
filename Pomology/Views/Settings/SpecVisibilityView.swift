import Defaults
import SwiftUI
#if os(iOS)
	import UIKit
#elseif os(macOS)
	import AppKit
#endif

/// Which kind of detail view `SpecVisibilityView` is previewing.
private enum SpecPreviewTarget: Hashable {
	case deviceCategory(DeviceCategory)
	case partKind(Part.Kind)
	case all
}

/// Interactive preview and picker for customising which specs appear by default across device pages,
/// part pages, tables and comparisons.
struct SpecVisibilityView: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(\.catalogue) private var catalogue
	@SpecVisibilitySetting private var specVisibility
	@State private var selectedTarget: SpecPreviewTarget?
	@State private var showsSectionOrder = false
	@State private var searchText = ""

	private var activeTarget: SpecPreviewTarget {
		if let selectedTarget { return selectedTarget }
		if let category = catalogue.currentDevice?.deviceCategory {
			return .deviceCategory(category)
		}
		if let firstCategory = availableDeviceCategories.first {
			return .deviceCategory(firstCategory)
		}
		return .all
	}

	private var availableDeviceCategories: [DeviceCategory] {
		DeviceCategory.allCases.filter { !catalogue.devices(in: $0).isEmpty }
	}

	private var availablePartKinds: [Part.Kind] {
		Part.Kind.allCases.filter { representativePart(for: $0) != nil }
	}

	private var searchTokens: [Substring] {
		searchText.trimmingCharacters(in: .whitespacesAndNewlines).split(whereSeparator: \.isWhitespace)
	}

	private var modeBinding: Binding<SpecVisibilityMode> {
		Binding {
			specVisibility.mode
		} set: { newValue in
			withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) {
				var updated = specVisibility
				if newValue == .custom, !updated.hasCustomOverrides {
					updated.customBaseIsAdvanced = true
				}
				updated.mode = newValue
				specVisibility = updated
			}
		}
	}

	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 40) {
				SpecVisibilityControlsCard(
					mode: modeBinding,
					activeTarget: activeTarget,
					deviceCategories: availableDeviceCategories,
					partKinds: availablePartKinds,
					representativeDevice: representativeDevice(for:),
					representativePart: representativePart(for:),
					onSelect: { target in
						withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) {
							selectedTarget = target
						}
					}
				)

				switch activeTarget {
					case let .deviceCategory(category):
						if let device = representativeDevice(for: category) {
							SpecVisibilityRowsPreview(
								rows: catalogue.rows(for: device),
								searchText: searchText,
								searchTokens: searchTokens,
								onToggle: toggle,
								onSetSection: setSection
							)
						}
					case let .partKind(kind):
						if let part = representativePart(for: kind) {
							SpecVisibilityRowsPreview(
								rows: partRows(for: part),
								searchText: searchText,
								searchTokens: searchTokens,
								onToggle: toggle,
								onSetSection: setSection
							)
						}
					case .all:
						SpecVisibilityAllSpecsScope(
							sampleRows: defaultSampleRows,
							searchText: searchText,
							searchTokens: searchTokens,
							onToggle: toggle,
							onSetSection: setSection
						)
				}
			}
			.frame(maxWidth: 680, alignment: .leading)
			.padding(.horizontal, 20)
			.padding(.vertical, 16)
			.frame(maxWidth: .infinity)
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
		.searchable(text: $searchText, prompt: Text("Search specs"))
		.navigationTitle("Customise Visible Specs")
		.toolbarTitleView("Customise Visible Specs")
		.toolbar {
			ToolbarItem(placement: .primaryAction) {
				Button {
					showsSectionOrder = true
				} label: {
					Label("Reorder Sections", systemImage: "arrow.up.arrow.down")
				}
				.help("Reorder spec sections")
			}
		}
		.sheet(isPresented: $showsSectionOrder) {
			SectionOrderSheet()
		}
		.haptic(.selection, trigger: specVisibility)
	}

	private var defaultSampleRows: [SpecRow] {
		let sample = catalogue.currentDevice
			?? catalogue.devices(in: .iphone).first
			?? catalogue.devices.first
		return sample.map(catalogue.rows(for:)) ?? []
	}

	/// Picks the user's device when it belongs to `category`, otherwise the newest device in `category`.
	private func representativeDevice(for category: DeviceCategory) -> Device? {
		if let own = catalogue.currentDevice, own.deviceCategory == category {
			return own
		}
		return catalogue.devices(in: category).first
	}

	/// Picks the newest part of `kind` that has specs.
	private func representativePart(for kind: Part.Kind) -> Part? {
		let listed = catalogue.listedParts(kind).filter { $0.type == kind && hasSpecs($0) }
		if let first = listed.first { return first }
		return catalogue.parts(kind).first(where: hasSpecs)
	}

	private func hasSpecs(_ part: Part) -> Bool {
		if !part.specs.isEmpty { return true }
		return part.variants?.contains { !$0.specs.isEmpty } ?? false
	}

	private func partRows(for part: Part) -> [SpecRow] {
		var result: [SpecRow] = []
		for property in catalogue.properties where !SpecVisibility.isAlwaysHidden(property) {
			if let spec = part.specs[property.key] {
				result.append(SpecRow(
					id: "\(part.id).\(property.key)",
					label: property.label,
					group: nil,
					property: property,
					spec: spec,
					source: spec.evidence?.first.flatMap { part.sources[$0.source] }
				))
			}
		}
		for variant in part.variants ?? [] {
			for property in catalogue.properties where !SpecVisibility.isAlwaysHidden(property) {
				if let spec = variant.specs[property.key] {
					result.append(SpecRow(
						id: "\(variant.id).\(property.key)",
						label: property.label,
						group: variant.name,
						property: property,
						spec: spec,
						source: spec.evidence?.first.flatMap { part.sources[$0.source] }
					))
				}
			}
		}
		return result
	}

	private func toggle(_ property: Property) {
		withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) {
			var updated = specVisibility
			updated.toggle(property)
			specVisibility = updated
		}
	}

	private func setSection(_ properties: [Property], visible: Bool) {
		withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) {
			var updated = specVisibility
			updated.setAll(properties, visible: visible)
			specVisibility = updated
		}
	}
}

private struct SpecVisibilityControlsCard: View {
	@Binding var mode: SpecVisibilityMode
	let activeTarget: SpecPreviewTarget
	let deviceCategories: [DeviceCategory]
	let partKinds: [Part.Kind]
	let representativeDevice: (DeviceCategory) -> Device?
	let representativePart: (Part.Kind) -> Part?
	let onSelect: (SpecPreviewTarget) -> Void

	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			MonospacedSegmentedControl(
				options: SpecVisibilityMode.allCases,
				title: \.title,
				selection: $mode
			)

			Divider()

			HStack(spacing: 12) {
				Text("Preview")
					.foregroundStyle(.secondary)
				Spacer(minLength: 8)
				SpecVisibilityPreviewMenu(
					activeTarget: activeTarget,
					deviceCategories: deviceCategories,
					partKinds: partKinds,
					representativeDevice: representativeDevice,
					representativePart: representativePart,
					onSelect: onSelect
				)
			}
		}
		.padding(16)
		.background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 16, style: .continuous))
	}
}

/// Native segmented control rendered in SF Mono (SwiftUI's segmented `Picker` ignores `.fontDesign(.monospaced)`).
private struct MonospacedSegmentedControl<Option: Hashable>: View {
	let options: [Option]
	let title: (Option) -> String
	@Binding var selection: Option

	var body: some View {
		#if os(iOS)
			IOSMonospacedSegmentedControl(options: options, title: title, selection: $selection)
		#elseif os(macOS)
			MacMonospacedSegmentedControl(options: options, title: title, selection: $selection)
		#endif
	}
}

#if os(iOS)
	private struct IOSMonospacedSegmentedControl<Option: Hashable>: UIViewRepresentable {
		let options: [Option]
		let title: (Option) -> String
		@Binding var selection: Option

		func makeCoordinator() -> Coordinator {
			Coordinator(self)
		}

		func makeUIView(context: Context) -> UISegmentedControl {
			let control = UISegmentedControl(items: options.map(title))
			control.setTitleTextAttributes(
				[.font: UIFont.monospacedSystemFont(ofSize: 13, weight: .medium)],
				for: .normal
			)
			control.setTitleTextAttributes(
				[.font: UIFont.monospacedSystemFont(ofSize: 13, weight: .semibold)],
				for: .selected
			)
			control.selectedSegmentIndex = options.firstIndex(of: selection) ?? 0
			control.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .valueChanged)
			return control
		}

		func updateUIView(_ control: UISegmentedControl, context: Context) {
			context.coordinator.parent = self
			let targetIndex = options.firstIndex(of: selection) ?? UISegmentedControl.noSegment
			if control.selectedSegmentIndex != targetIndex {
				control.selectedSegmentIndex = targetIndex
			}
		}

		final class Coordinator: NSObject {
			var parent: IOSMonospacedSegmentedControl

			init(_ parent: IOSMonospacedSegmentedControl) {
				self.parent = parent
			}

			@objc func changed(_ sender: UISegmentedControl) {
				let index = sender.selectedSegmentIndex
				guard parent.options.indices.contains(index) else { return }
				parent.selection = parent.options[index]
			}
		}
	}
#elseif os(macOS)
	private struct MacMonospacedSegmentedControl<Option: Hashable>: NSViewRepresentable {
		let options: [Option]
		let title: (Option) -> String
		@Binding var selection: Option

		func makeCoordinator() -> Coordinator {
			Coordinator(self)
		}

		func makeNSView(context: Context) -> NSSegmentedControl {
			let control = NSSegmentedControl(
				labels: options.map(title),
				trackingMode: .selectOne,
				target: context.coordinator,
				action: #selector(Coordinator.changed(_:))
			)
			control.font = NSFont.monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .medium)
			control.segmentDistribution = .fillEqually
			control.selectedSegment = options.firstIndex(of: selection) ?? 0
			return control
		}

		func updateNSView(_ control: NSSegmentedControl, context: Context) {
			context.coordinator.parent = self
			let targetIndex = options.firstIndex(of: selection) ?? -1
			if control.selectedSegment != targetIndex {
				control.selectedSegment = targetIndex
			}
		}

		final class Coordinator: NSObject {
			var parent: MacMonospacedSegmentedControl

			init(_ parent: MacMonospacedSegmentedControl) {
				self.parent = parent
			}

			@objc func changed(_ sender: NSSegmentedControl) {
				let index = sender.selectedSegment
				guard parent.options.indices.contains(index) else { return }
				parent.selection = parent.options[index]
			}
		}
	}
#endif

private struct SpecVisibilityPreviewMenu: View {
	let activeTarget: SpecPreviewTarget
	let deviceCategories: [DeviceCategory]
	let partKinds: [Part.Kind]
	let representativeDevice: (DeviceCategory) -> Device?
	let representativePart: (Part.Kind) -> Part?
	let onSelect: (SpecPreviewTarget) -> Void

	var body: some View {
		Menu {
			Section("Devices") {
				ForEach(deviceCategories) { category in
					if let device = representativeDevice(category) {
						let target = SpecPreviewTarget.deviceCategory(category)
						Toggle(isOn: Binding {
							activeTarget == target
						} set: { isOn in
							if isOn { onSelect(target) }
						}) {
							Label("\(category.title) (\(device.name))", systemImage: category.symbol)
						}
					}
				}
			}

			if !partKinds.isEmpty {
				Section("Chips & Accessories") {
					ForEach(partKinds) { kind in
						if let part = representativePart(kind) {
							let target = SpecPreviewTarget.partKind(kind)
							Toggle(isOn: Binding {
								activeTarget == target
							} set: { isOn in
								if isOn { onSelect(target) }
							}) {
								Label("\(kind.title) (\(part.name))", systemImage: kind.symbol)
							}
						}
					}
				}
			}

			Divider()

			Toggle(isOn: Binding {
				activeTarget == .all
			} set: { isOn in
				if isOn { onSelect(.all) }
			}) {
				Label("All Specs", systemImage: "list.bullet")
			}
		} label: {
			HStack(spacing: 6) {
				previewIcon
				Text(previewTitle)
					.lineLimit(1)
				Image(systemName: "chevron.up.chevron.down")
					.font(.caption2)
					.foregroundStyle(.secondary)
			}
		}
		.buttonStyle(.plain)
	}

	@ViewBuilder private var previewIcon: some View {
		switch activeTarget {
			case let .deviceCategory(category):
				if let device = representativeDevice(category) {
					DeviceArt(device: device)
						.frame(width: 22, height: 22)
						.clipShape(.rect(cornerRadius: 5, style: .continuous))
				}
			case let .partKind(kind):
				if let part = representativePart(kind) {
					PartArt(part: part)
						.frame(width: 22, height: 22)
						.clipShape(.rect(cornerRadius: 5, style: .continuous))
				}
			case .all:
				Image(systemName: "list.bullet")
					.imageScale(.small)
					.foregroundStyle(.secondary)
		}
	}

	private var previewTitle: String {
		switch activeTarget {
			case let .deviceCategory(category):
				representativeDevice(category)?.name ?? category.title
			case let .partKind(kind):
				representativePart(kind)?.name ?? kind.title
			case .all:
				"All Specs"
		}
	}
}

private struct SpecVisibilityRowsPreview: View {
	@Environment(\.catalogue) private var catalogue
	@SpecVisibilitySetting private var specVisibility
	@Default(.units) private var units
	let rows: [SpecRow]
	let searchText: String
	let searchTokens: [Substring]
	let onToggle: (Property) -> Void
	let onSetSection: ([Property], Bool) -> Void

	var body: some View {
		let formatter = SpecFormatter(units: units, catalogue: catalogue)
		let visibleRows = rows.filter { !SpecVisibility.isAlwaysHidden($0.property) }
		let ordered = specVisibility.orderedSections(from: catalogue.sections)
		let matchingSections = ordered.compactMap { section -> (section: PropertySection, rows: [SpecRow])? in
			let sectionRows = visibleRows.filter { $0.property.section == section.id && matches($0, sectionTitle: section.title, formatter: formatter) }
			return sectionRows.isEmpty ? nil : (section, sectionRows)
		}

		if matchingSections.isEmpty {
			ContentUnavailableView.search(text: searchText)
				.frame(maxWidth: .infinity)
				.padding(.top, 24)
		} else {
			ForEach(matchingSections, id: \.section.id) { entry in
				SpecVisibilityPreviewSection(
					section: entry.section,
					rows: entry.rows,
					formatter: formatter,
					onToggle: onToggle,
					onSetSection: onSetSection
				)
			}
		}
	}

	private func matches(_ row: SpecRow, sectionTitle: String, formatter: SpecFormatter) -> Bool {
		guard !searchTokens.isEmpty else { return true }
		return FuzzyTextSearch.matches([row.label, sectionTitle, formatter.plain(row)], query: searchText)
	}
}

private struct SpecVisibilityPreviewSection: View {
	@SpecVisibilitySetting private var specVisibility
	let section: PropertySection
	let rows: [SpecRow]
	let formatter: SpecFormatter
	let onToggle: (Property) -> Void
	let onSetSection: ([Property], Bool) -> Void

	var body: some View {
		let groups = rows.reduce(into: [String?]()) { if !$0.contains($1.group) { $0.append($1.group) } }
		let properties = uniqueProperties(in: rows)
		let anyVisible = specVisibility.hasVisibleSpecs(in: properties)

		VStack(alignment: .leading, spacing: 14) {
			SpecVisibilitySectionHeader(section: section, anyVisible: anyVisible) {
				onSetSection(properties, !anyVisible)
			}
			VStack(alignment: .leading, spacing: 18) {
				ForEach(groups, id: \.self) { group in
					VStack(alignment: .leading, spacing: 0) {
						if let group {
							Text(group).font(.headline).padding(.bottom, 4)
						}
						let groupRows = rows.filter { $0.group == group }
						ForEach(groupRows) { row in
							SpecVisibilityToggleRow(
								label: row.label,
								valueText: formatter.text(row),
								plainValue: formatter.plain(row),
								isKnownValue: row.isKnown,
								isVisible: specVisibility.isVisible(row.property)
							) {
								onToggle(row.property)
							}
							if row.id != groupRows.last?.id { Divider() }
						}
					}
				}
			}
		}
	}

	private func uniqueProperties(in rows: [SpecRow]) -> [Property] {
		var seen = Set<String>()
		return rows.map(\.property).filter { seen.insert($0.key).inserted }
	}
}

private struct SpecVisibilityAllSpecsScope: View {
	@Environment(\.catalogue) private var catalogue
	@SpecVisibilitySetting private var specVisibility
	@Default(.units) private var units
	let sampleRows: [SpecRow]
	let searchText: String
	let searchTokens: [Substring]
	let onToggle: (Property) -> Void
	let onSetSection: ([Property], Bool) -> Void

	var body: some View {
		let formatter = SpecFormatter(units: units, catalogue: catalogue)
		let firstRowByKey = Dictionary(sampleRows.map { ($0.property.key, $0) }) { first, _ in first }
		let ordered = specVisibility.orderedSections(from: catalogue.sections)
		let matchingSections = ordered.compactMap { section -> (section: PropertySection, properties: [Property])? in
			let properties = catalogue.properties.filter {
				!SpecVisibility.isAlwaysHidden($0)
					&& $0.section == section.id
					&& matches($0, sample: firstRowByKey[$0.key], sectionTitle: section.title, formatter: formatter)
			}
			return properties.isEmpty ? nil : (section, properties)
		}

		if matchingSections.isEmpty {
			ContentUnavailableView.search(text: searchText)
				.frame(maxWidth: .infinity)
				.padding(.top, 24)
		} else {
			ForEach(matchingSections, id: \.section.id) { entry in
				let anyVisible = specVisibility.hasVisibleSpecs(in: entry.properties)
				VStack(alignment: .leading, spacing: 14) {
					SpecVisibilitySectionHeader(section: entry.section, anyVisible: anyVisible) {
						onSetSection(entry.properties, !anyVisible)
					}
					VStack(alignment: .leading, spacing: 0) {
						ForEach(entry.properties) { property in
							let sample = firstRowByKey[property.key]
							let fallback = applicabilityLabel(for: property)
							SpecVisibilityToggleRow(
								label: property.label,
								valueText: sample.map { formatter.text($0) } ?? Text(fallback),
								plainValue: sample.map { formatter.plain($0) } ?? fallback,
								isKnownValue: sample?.isKnown ?? false,
								isVisible: specVisibility.isVisible(property)
							) {
								onToggle(property)
							}
							if property.id != entry.properties.last?.id { Divider() }
						}
					}
				}
			}
		}
	}

	private func matches(_ property: Property, sample: SpecRow?, sectionTitle: String, formatter: SpecFormatter) -> Bool {
		guard !searchTokens.isEmpty else { return true }
		let parts = [
			property.label,
			sectionTitle,
			sample.map { formatter.plain($0) } ?? applicabilityLabel(for: property),
			property.help ?? "",
		]
		return FuzzyTextSearch.matches(parts, query: searchText)
	}

	private func applicabilityLabel(for property: Property) -> String {
		if let categories = property.categories, !categories.isEmpty {
			let names = categories.compactMap { DeviceCategory(rawValue: $0)?.title }
			if !names.isEmpty { return names.joined(separator: ", ") }
		}
		return switch property.scope {
			case .device: "All Devices"
			case .screen: "Displays"
			case .camera: "Cameras"
			case .chip: "Chips"
			case .pencil: "Apple Pencil"
			case .keyboard: "Keyboards"
			case .configuration: "Mac Configurations"
			case .band: "Watch Bands"
			case .airtag: "AirTag"
			case .display: "Apple Displays"
			case .remote: "Apple TV Remotes"
			case .accessory: "Accessories"
			case .watchCase: "Apple Watch Cases"
			case .product: "Standalone Accessories"
			case .chargingCase: "AirPods Charging Cases"
		}
	}
}

private struct SpecVisibilitySectionHeader: View {
	let section: PropertySection
	let anyVisible: Bool
	let toggleAll: () -> Void

	var body: some View {
		HStack(alignment: .firstTextBaseline, spacing: 8) {
			Label(section.title, systemImage: section.symbol)
				.font(.title2.bold())
				.opacity(anyVisible ? 1 : 0.45)
				.accessibilityAddTraits(.isHeader)
			Spacer(minLength: 8)
			Button(anyVisible ? "Hide All" : "Show All", action: toggleAll)
				.font(.caption)
				.foregroundStyle(.secondary)
				.buttonStyle(.borderless)
		}
	}
}

/// Sheet for dragging spec sections into a custom order.
private struct SectionOrderSheet: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(\.dismiss) private var dismiss
	@SpecVisibilitySetting private var specVisibility

	private var reorderableSections: [PropertySection] {
		specVisibility.orderedSections(from: catalogue.sections).filter { $0.id != "overview" }
	}

	var body: some View {
		NavigationStack {
			List {
				ForEach(reorderableSections) { section in
					Label(section.title, systemImage: section.symbol)
				}
				.onMove { source, destination in
					var ids = reorderableSections.map(\.id)
					ids.move(fromOffsets: source, toOffset: destination)
					specVisibility.sectionOrder = ids
				}
			}
			#if os(iOS)
			.environment(\.editMode, .constant(.active))
			#endif
			.scrollContentBackground(.hidden)
			.scrollEdgeEffectStyle(.soft, for: .all)
			.navigationTitle("Reorder Sections")
			.toolbarTitleView("Reorder Sections")
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button("Reset") {
						specVisibility.sectionOrder = []
					}
					.disabled(specVisibility.sectionOrder.isEmpty)
				}
				ToolbarItem(placement: .confirmationAction) {
					Button("Done") { dismiss() }
				}
			}
		}
		#if os(macOS)
		.frame(minWidth: 360, minHeight: 480)
		#endif
	}
}
