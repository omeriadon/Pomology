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
	@State private var expandedFinishes: Set<String> = []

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

		return List {
			Section {
				shadeFilterBar(shades: availableShades)
			}
			.listRowBackground(Color.clear)
			.listRowSeparator(.hidden)
			.listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))

			ForEach(sections) { section in
				Section {
					ForEach(section.finishes) { finish in
						let entries = DeviceEntry.rows(
							for: finish.devices,
							combine: combineVariants,
							currentDeviceID: catalogue.currentDevice?.id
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
		}
		.animation(.snappy, value: selectedShade)
		.animation(.snappy, value: selectedCategories)
		.animation(.snappy, value: expandedFinishes)
		.onChange(of: selectedCategories) { _, newCategories in
			guard let selectedShade else { return }
			if !index.availableShades(for: newCategories).contains(selectedShade) {
				self.selectedShade = nil
			}
		}
		.overlay {
			if sections.isEmpty {
				if !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
					ContentUnavailableView.search(text: search)
				} else {
					ContentUnavailableView {
						Label("No Colours", systemImage: UtilityKind.colourBrowser.symbol)
					} description: {
						Text("Nothing matches the current filters.")
					} actions: {
						if selectedShade != nil || !selectedCategories.isEmpty {
							Button("Clear Filters") {
								selectedShade = nil
								selectedCategories = []
							}
						}
					}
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

	private func shadeFilterBar(shades: [ShadeFamily]) -> some View {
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

	private func toggle(_ id: String) {
		if expandedFinishes.contains(id) {
			expandedFinishes.remove(id)
		} else {
			expandedFinishes.insert(id)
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

	var body: some View {
		Button(action: toggle) {
			HStack(spacing: 14) {
				SwatchDot(hex: finish.swatch.hex, size: 36)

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

				Spacer(minLength: 8)

				Image(systemName: "chevron.right")
					.font(.footnote.weight(.semibold))
					.foregroundStyle(.tertiary)
					.rotationEffect(.degrees(isExpanded ? 90 : 0))
			}
			.frame(maxWidth: .infinity, alignment: .leading)
			.contentShape(.rect)
			.padding(.vertical, 2)
		}
		.buttonStyle(.plain)
		.accessibilityElement(children: .ignore)
		.accessibilityLabel("\(finish.name), \(finish.swatch.hexString), \(countText)")
		.accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
		.accessibilityHint("Shows the devices available in this finish.")
	}
}

private struct SwatchDot: View {
	let hex: UInt32
	let size: CGFloat

	var body: some View {
		Circle()
			.fill(Color(hex: hex).gradient)
			.frame(width: size, height: size)
			.overlay {
				Circle()
					.strokeBorder(.primary.opacity(0.16), lineWidth: size >= 24 ? 1 : 0.75)
			}
			.accessibilityHidden(true)
	}
}

private extension Color {
	init(hex: UInt32) {
		self.init(
			.sRGB,
			red: Double((hex >> 16) & 0xFF) / 255,
			green: Double((hex >> 8) & 0xFF) / 255,
			blue: Double(hex & 0xFF) / 255
		)
	}
}
