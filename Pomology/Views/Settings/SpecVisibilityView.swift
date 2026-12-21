import Defaults
import SwiftUI

private enum SpecVisibilityScope: Hashable {
	case preview, all
}

/// Interactive preview and picker for customising which specs appear by default across device pages,
/// tables and comparisons.
struct SpecVisibilityView: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(\.catalogue) private var catalogue
	@Environment(\.dismiss) private var dismiss
	@SpecVisibilitySetting private var specVisibility
	@State private var selectedDeviceID: String?
	@State private var scope: SpecVisibilityScope = .preview
	@State private var searchText = ""
	var showsDismiss = false

	private var previewDevice: Device? {
		selectedDeviceID.flatMap(catalogue.device)
			?? catalogue.currentDevice
			?? catalogue.devices(in: .iphone).first
			?? catalogue.devices.first
	}

	private var customCount: Int {
		catalogue.properties.count(where: { specVisibility.isCustomised($0) })
	}

	private var searchTokens: [Substring] {
		searchText.trimmingCharacters(in: .whitespacesAndNewlines).split(whereSeparator: \.isWhitespace)
	}

	private var showsAdvancedBinding: Binding<Bool> {
		Binding {
			specVisibility.showsAdvanced
		} set: { newValue in
			withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) {
				$specVisibility.showsAdvanced.wrappedValue = newValue
			}
		}
	}

	private var summaryText: String {
		if customCount > 0 {
			return "\(customCount) custom \(customCount == 1 ? "spec" : "specs") — tap any row to show or hide"
		}
		if specVisibility.showsAdvanced {
			return "Showing all specs. Tap any row to hide it."
		}
		return "Advanced specs are dimmed. Tap any row to show or hide it."
	}

	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 28) {
				SpecVisibilityControlsCard(
					showsAdvanced: showsAdvancedBinding,
					previewDevice: previewDevice,
					selectedDeviceID: $selectedDeviceID,
					scope: $scope,
					summaryText: summaryText,
					hasOverrides: specVisibility.hasOverrides,
					onReset: resetCustomisations
				)

				switch scope {
					case .preview:
						if let device = previewDevice {
							SpecVisibilityPreviewScope(
								device: device,
								searchText: searchText,
								searchTokens: searchTokens,
								onToggle: toggle,
								onSetSection: setSection,
								onShowAll: showAllSpecs
							)
						}
					case .all:
						SpecVisibilityAllSpecsScope(
							previewDevice: previewDevice,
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
				Button("Reset") {
					resetCustomisations()
				}
				.disabled(!specVisibility.hasOverrides)
			}
			if showsDismiss {
				ToolbarItem(placement: .confirmationAction) {
					Button("Done") { dismiss() }
				}
			}
		}
		.haptic(.selection, trigger: specVisibility)
	}

	private func showAllSpecs() {
		withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) {
			scope = .all
		}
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

	private func resetCustomisations() {
		withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) {
			var updated = specVisibility
			updated.resetOverrides()
			specVisibility = updated
		}
	}
}

private struct SpecVisibilityControlsCard: View {
	@Binding var showsAdvanced: Bool
	let previewDevice: Device?
	@Binding var selectedDeviceID: String?
	@Binding var scope: SpecVisibilityScope
	let summaryText: String
	let hasOverrides: Bool
	let onReset: () -> Void

	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			Toggle("Show Advanced Specs", isOn: $showsAdvanced)
				.toggleAccent()

			if let device = previewDevice {
				Divider()
				HStack(spacing: 12) {
					Text("Preview Device")
						.foregroundStyle(.secondary)
					Spacer(minLength: 8)
					SpecVisibilityDeviceMenu(current: device, selectedDeviceID: $selectedDeviceID)
				}
			}

			Divider()

			Picker("Scope", selection: $scope) {
				Text("Preview").tag(SpecVisibilityScope.preview)
				Text("All Specs").tag(SpecVisibilityScope.all)
			}
			.pickerStyle(.segmented)

			HStack(alignment: .firstTextBaseline, spacing: 8) {
				Text(summaryText)
					.font(.caption)
					.foregroundStyle(.secondary)
				Spacer(minLength: 8)
				if hasOverrides {
					Button("Reset Custom Specs", action: onReset)
						.font(.caption)
						.buttonStyle(.borderless)
				}
			}
		}
		.padding(16)
		.background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 16, style: .continuous))
	}
}

private struct SpecVisibilityDeviceMenu: View {
	@Environment(\.catalogue) private var catalogue
	let current: Device
	@Binding var selectedDeviceID: String?

	var body: some View {
		Menu {
			if let own = catalogue.currentDevice {
				Button {
					selectedDeviceID = own.id
				} label: {
					Label("This Device (\(own.name))", systemImage: own.symbol)
				}
				Divider()
			}
			ForEach(DeviceCategory.allCases) { category in
				let devices = catalogue.devices(in: category)
				if !devices.isEmpty {
					Menu(category.title, systemImage: category.symbol) {
						ForEach(devices) { device in
							Toggle(isOn: Binding {
								device.id == current.id
							} set: { isOn in
								if isOn { selectedDeviceID = device.id }
							}) {
								Text(device.name)
							}
						}
					}
				}
			}
		} label: {
			HStack(spacing: 6) {
				DeviceArt(device: current)
					.frame(width: 22, height: 22)
					.clipShape(.rect(cornerRadius: 5, style: .continuous))
				Text(current.name)
					.lineLimit(1)
				Image(systemName: "chevron.up.chevron.down")
					.font(.caption2)
					.foregroundStyle(.secondary)
			}
		}
		.buttonStyle(.plain)
	}
}

private struct SpecVisibilityPreviewScope: View {
	@Environment(\.catalogue) private var catalogue
	@Default(.units) private var units
	let device: Device
	let searchText: String
	let searchTokens: [Substring]
	let onToggle: (Property) -> Void
	let onSetSection: ([Property], Bool) -> Void
	let onShowAll: () -> Void

	var body: some View {
		let formatter = SpecFormatter(units: units, catalogue: catalogue)
		let allRows = catalogue.rows(for: device)
		let matchingSections = catalogue.sections.compactMap { section -> (section: PropertySection, rows: [SpecRow])? in
			let rows = allRows.filter { $0.property.section == section.id && matches($0, sectionTitle: section.title, formatter: formatter) }
			return rows.isEmpty ? nil : (section, rows)
		}

		if searchTokens.isEmpty {
			HStack(spacing: 14) {
				DeviceArt(device: device)
					.frame(width: 54, height: 54)
					.clipShape(.rect(cornerRadius: 12, style: .continuous))
				VStack(alignment: .leading, spacing: 2) {
					Text(device.name)
						.font(.title3.bold())
					Text("Tap any spec to toggle whether it appears by default.")
						.font(.caption)
						.foregroundStyle(.secondary)
				}
			}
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
			if searchTokens.isEmpty {
				Button("View All \(catalogue.properties.count) Specs", action: onShowAll)
					.font(.subheadline)
					.buttonStyle(.borderless)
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
		let anyVisible = properties.contains { specVisibility.isVisible($0) }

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
								isVisible: specVisibility.isVisible(row.property),
								isCustomised: specVisibility.isCustomised(row.property)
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
	let previewDevice: Device?
	let searchText: String
	let searchTokens: [Substring]
	let onToggle: (Property) -> Void
	let onSetSection: ([Property], Bool) -> Void

	var body: some View {
		let formatter = SpecFormatter(units: units, catalogue: catalogue)
		let previewRows = previewDevice.map(catalogue.rows(for:)) ?? []
		let firstRowByKey = Dictionary(previewRows.map { ($0.property.key, $0) }) { first, _ in first }
		let matchingSections = catalogue.sections.compactMap { section -> (section: PropertySection, properties: [Property])? in
			let properties = catalogue.properties.filter {
				$0.section == section.id && matches($0, sample: firstRowByKey[$0.key], sectionTitle: section.title, formatter: formatter)
			}
			return properties.isEmpty ? nil : (section, properties)
		}

		if matchingSections.isEmpty {
			ContentUnavailableView.search(text: searchText)
				.frame(maxWidth: .infinity)
				.padding(.top, 24)
		} else {
			ForEach(matchingSections, id: \.section.id) { entry in
				let anyVisible = entry.properties.contains { specVisibility.isVisible($0) }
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
								isVisible: specVisibility.isVisible(property),
								isCustomised: specVisibility.isCustomised(property)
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
				.accessibilityAddTraits(.isHeader)
			Spacer(minLength: 8)
			Button(anyVisible ? "Hide All" : "Show All", action: toggleAll)
				.font(.caption)
				.foregroundStyle(.secondary)
				.buttonStyle(.borderless)
		}
	}
}
