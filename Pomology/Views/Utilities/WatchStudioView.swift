import SwiftUI

/// Pair an Apple Watch case and finish with a band using front-facing Watch Studio layers.
struct WatchStudioView: View {
	@Environment(\.catalogue) private var catalogue
	@State private var selectedWatch: Device?
	@State private var selectedFinishID: String?
	@State private var selectedBandID: String?
	@State private var selectedFamilyID: String?
	@State private var search = ""

	private var imageIndexToken: String? {
		CatalogueStore.shared.state?.imageIndex
	}

	private var studio: WatchStudioIndex {
		WatchStudioIndex(catalogue: catalogue, availableAssets: Set(CatalogueFiles.imageIndex().images.keys))
	}

	var body: some View {
		let studio = studio
		Group {
			if studio.watches.isEmpty || studio.bands.isEmpty {
				UtilityPrompt(
					title: "Watch Studio Unavailable",
					symbol: "applewatch.watchface",
					message: "Watch Studio photos haven't been downloaded yet. Check your catalogue downloads in Settings."
				)
			} else {
				content(studio)
			}
		}
		.task(id: imageIndexToken) {
			applyDefaults(in: self.studio)
		}
		.onAppear {
			applyDefaults(in: studio)
		}
	}

	private func content(_ studio: WatchStudioIndex) -> some View {
		let watch = selectedWatch.flatMap { current in studio.watches.first { $0.id == current.id } } ?? studio.watches.first
		let finishes = watch.map { studio.finishes(for: $0) } ?? []
		let finish = finishes.first { $0.id == selectedFinishID } ?? finishes.first
		let band = studio.bands.first { $0.id == selectedBandID } ?? studio.bands.first
		let filteredBands = studio.filteredBands(familyID: selectedFamilyID, query: search)

		return GeometryReader { proxy in
			let isWide = proxy.size.width >= 760
			if isWide {
				HStack(alignment: .top, spacing: 20) {
					WatchStudioStage(
						watch: watch,
						finish: finish,
						band: band,
						previewSize: min(max(proxy.size.width * 0.34, 240), 340),
						isCompact: false
					)
					.frame(width: min(max(proxy.size.width * 0.38, 290), 390))

					ScrollView {
						controls(
							studio: studio,
							watch: watch,
							finishes: finishes,
							finish: finish,
							band: band,
							filteredBands: filteredBands
						)
						.padding(.bottom, 24)
					}
					.scrollIndicators(.automatic)
				}
				.padding(.horizontal, 20)
				.padding(.top, 12)
			} else {
				VStack(spacing: 0) {
					WatchStudioStage(
						watch: watch,
						finish: finish,
						band: band,
						previewSize: min(210, max(150, proxy.size.height * 0.28)),
						isCompact: true
					)
					.padding(.horizontal, 16)
					.padding(.vertical, 12)

					Divider()

					ScrollView {
						controls(
							studio: studio,
							watch: watch,
							finishes: finishes,
							finish: finish,
							band: band,
							filteredBands: filteredBands
						)
						.padding(16)
					}
				}
			}
		}
		.searchable(text: $search, prompt: Text("Band colour or family"))
		.toolbar {
			ToolbarItem(placement: .primaryAction) {
				Button("Shuffle", systemImage: "shuffle") {
					shuffle(in: studio)
				}
			}
		}
	}

	private func controls(
		studio: WatchStudioIndex,
		watch: Device?,
		finishes: [Finish],
		finish: Finish?,
		band: WatchStudioBand?,
		filteredBands: [WatchStudioBand]
	) -> some View {
		VStack(alignment: .leading, spacing: 18) {
			// Case & Finish
			VStack(alignment: .leading, spacing: 10) {
				Text("Case")
					.font(.headline)

				VStack(spacing: 0) {
					DevicePickerRow(
						title: "Apple Watch",
						device: Binding(
							get: { watch },
							set: { newWatch in
								selectedWatch = newWatch
								if let newWatch {
									let available = studio.finishes(for: newWatch)
									if !available.contains(where: { $0.id == selectedFinishID }) {
										selectedFinishID = available.first?.id
									}
								}
							}
						),
						devices: studio.watches
					)
					.padding(.horizontal, 14)
					.padding(.vertical, 10)
				}
				.background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 12, style: .continuous))

				if !finishes.isEmpty {
					ScrollView(.horizontal) {
						HStack(spacing: 8) {
							ForEach(finishes) { item in
								let isSelected = item.id == finish?.id
								Button {
									selectedFinishID = item.id
								} label: {
									HStack(spacing: 7) {
										SwatchDot(hex: item.appearance?.body.colour.hex ?? 0x8E8E93, size: 13)
										Text(item.name)
											.font(.subheadline)
											.lineLimit(1)
									}
									.padding(.horizontal, 11)
									.padding(.vertical, 7)
									.background(
										isSelected ? AnyShapeStyle(.tint.opacity(0.15)) : AnyShapeStyle(.quaternary.opacity(0.4)),
										in: .capsule
									)
									.overlay {
										Capsule()
											.strokeBorder(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear), lineWidth: 1.5)
									}
								}
								.buttonStyle(.plain)
							}
						}
						.padding(.vertical, 2)
					}
					.scrollIndicators(.hidden)
				}
			}

			// Bands
			VStack(alignment: .leading, spacing: 10) {
				HStack(alignment: .firstTextBaseline) {
					Text("Band")
						.font(.headline)
					Spacer()
					Text("\(filteredBands.count)")
						.font(.subheadline.monospacedDigit())
						.foregroundStyle(.secondary)
				}

				ScrollView(.horizontal) {
					HStack(spacing: 8) {
						familyChip(title: "All", isSelected: selectedFamilyID == nil) {
							selectedFamilyID = nil
						}
						ForEach(studio.families) { family in
							familyChip(title: family.name, isSelected: selectedFamilyID == family.id) {
								selectedFamilyID = selectedFamilyID == family.id ? nil : family.id
							}
						}
					}
					.padding(.vertical, 2)
				}
				.scrollIndicators(.hidden)

				if filteredBands.isEmpty {
					ContentUnavailableView.search(text: search)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 24)
				} else {
					LazyVGrid(
						columns: [GridItem(.adaptive(minimum: 84, maximum: 108), spacing: 10)],
						spacing: 12
					) {
						ForEach(filteredBands) { item in
							let isSelected = item.id == band?.id
							WatchStudioBandTile(
								item: item,
								showsFamily: selectedFamilyID == nil,
								isSelected: isSelected
							) {
								selectedBandID = item.id
							}
						}
					}
				}
			}
		}
	}

	private func familyChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
		Button(action: action) {
			Text(title)
				.font(.subheadline)
				.lineLimit(1)
				.padding(.horizontal, 11)
				.padding(.vertical, 6)
				.background(
					isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary.opacity(0.4)),
					in: .capsule
				)
				.foregroundStyle(isSelected ? .white : .primary)
		}
		.buttonStyle(.plain)
	}

	private func applyDefaults(in studio: WatchStudioIndex) {
		if selectedWatch == nil, let first = studio.watches.first {
			selectedWatch = first
			selectedFinishID = studio.finishes(for: first).first?.id
		}
		if selectedBandID == nil {
			let preferred = studio.bands.first { $0.part.id == "sport-band" } ?? studio.bands.first
			selectedBandID = preferred?.id
		}
	}

	private func shuffle(in studio: WatchStudioIndex) {
		if let randomWatch = studio.watches.randomElement() {
			selectedWatch = randomWatch
			selectedFinishID = studio.finishes(for: randomWatch).randomElement()?.id
		}
		let pool = studio.filteredBands(familyID: selectedFamilyID, query: search)
		if let randomBand = (pool.isEmpty ? studio.bands : pool).randomElement() {
			selectedBandID = randomBand.id
		}
	}
}

// MARK: - Preview Stage

private struct WatchStudioStage: View {
	let watch: Device?
	let finish: Finish?
	let band: WatchStudioBand?
	let previewSize: CGFloat
	let isCompact: Bool

	private var caseAsset: String? {
		guard let watch, let finish else { return nil }
		return WatchStudioIndex.caseAsset(watchID: watch.id, finishID: finish.id)
	}

	var body: some View {
		Group {
			if isCompact {
				HStack(spacing: 14) {
					watchComposite
					summary(alignment: .leading)
						.frame(maxWidth: .infinity, alignment: .leading)
				}
				.padding(12)
			} else {
				VStack(spacing: 16) {
					watchComposite
					summary(alignment: .center)
				}
				.frame(maxWidth: .infinity)
				.padding(20)
			}
		}
		.background(.quaternary.opacity(0.3), in: .rect(cornerRadius: 20, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 20, style: .continuous)
				.strokeBorder(.primary.opacity(0.06), lineWidth: 1)
		}
	}

	private var watchComposite: some View {
		ZStack {
			if let band {
				CatalogueImage(asset: band.asset, quality: .large) {
					ProgressView()
						.controlSize(.small)
				}
				.id(band.asset)
				.transition(.opacity)
			}
			if let caseAsset {
				CatalogueImage(asset: caseAsset, quality: .large) {
					Color.clear
				}
				.id(caseAsset)
				.transition(.opacity)
			}
		}
		.frame(width: previewSize, height: previewSize)
		.animation(.smooth(duration: 0.2), value: band?.asset)
		.animation(.smooth(duration: 0.2), value: caseAsset)
		.accessibilityElement(children: .ignore)
		.accessibilityLabel(accessibilityDescription)
	}

	private func summary(alignment: HorizontalAlignment) -> some View {
		VStack(alignment: alignment, spacing: 4) {
			if let watch {
				Text(watch.name)
					.font(isCompact ? .subheadline.weight(.semibold) : .headline)
					.multilineTextAlignment(alignment == .center ? .center : .leading)
			}
			if let finish {
				Text(finish.name)
					.font(.subheadline)
					.foregroundStyle(.secondary)
			}
			if let band {
				Text(band.card.name)
					.font(.subheadline.weight(.medium))
					.padding(.top, 4)
				Text(bandSubtitle(band))
					.font(.caption)
					.foregroundStyle(.secondary)
			}
		}
	}

	private func bandSubtitle(_ band: WatchStudioBand) -> String {
		if let release = band.card.release {
			return "\(band.part.name) · \(release)"
		}
		return band.part.name
	}

	private var accessibilityDescription: String {
		[watch?.name, finish?.name, band.map { "\($0.card.name) \($0.part.name)" }]
			.compactMap(\.self)
			.joined(separator: ", ")
	}
}

// MARK: - Band Grid Tile

private struct WatchStudioBandTile: View {
	let item: WatchStudioBand
	let showsFamily: Bool
	let isSelected: Bool
	let action: () -> Void

	var body: some View {
		Button(action: action) {
			VStack(spacing: 6) {
				CatalogueImage(item.asset, quality: .thumbnail)
					.padding(6)
					.frame(maxWidth: .infinity)
					.aspectRatio(1, contentMode: .fit)
					.background(.quaternary.opacity(0.35), in: .rect(cornerRadius: 12, style: .continuous))
					.overlay {
						RoundedRectangle(cornerRadius: 12, style: .continuous)
							.strokeBorder(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(0.06)), lineWidth: isSelected ? 2 : 1)
					}

				VStack(spacing: 1) {
					Text(item.card.name)
						.font(.caption.weight(isSelected ? .semibold : .regular))
						.foregroundStyle(isSelected ? .primary : .primary)
						.lineLimit(2)
						.multilineTextAlignment(.center)
					if showsFamily {
						Text(item.part.name)
							.font(.caption2)
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
				}
				.frame(maxWidth: .infinity)
			}
		}
		.buttonStyle(.plain)
	}
}

// MARK: - Studio Index

private struct WatchStudioBand: Identifiable, Hashable {
	let part: Part
	let card: ChartBand
	let asset: String

	var id: String { "\(part.id)/\(card.id)" }
}

private struct WatchStudioIndex {
	let watches: [Device]
	let families: [Part]
	let bands: [WatchStudioBand]
	private let availableAssets: Set<String>

	static func caseAsset(watchID: String, finishID: String) -> String {
		"Devices/Watch/Studio/Cases/\(watchID)/\(finishID)"
	}

	static func bandAsset(familyID: String, bandID: String) -> String {
		"Devices/Watch/Studio/Bands/\(familyID)/\(bandID)"
	}

	init(catalogue: Catalogue, availableAssets: Set<String>) {
		self.availableAssets = availableAssets

		watches = catalogue.devices(in: .watch).filter { watch in
			watch.finishes.contains { finish in
				availableAssets.contains(Self.caseAsset(watchID: watch.id, finishID: finish.id))
			}
		}

		let bandParts = catalogue.parts(.band).sorted { lhs, rhs in
			(lhs.chart?.order ?? Int.max) < (rhs.chart?.order ?? Int.max)
		}

		var collectedFamilies: [Part] = []
		var collectedBands: [WatchStudioBand] = []
		for part in bandParts {
			guard let chart = part.chart else { continue }
			let matched = chart.bands.compactMap { card -> WatchStudioBand? in
				let asset = Self.bandAsset(familyID: part.id, bandID: card.id)
				guard availableAssets.contains(asset) else { return nil }
				return WatchStudioBand(part: part, card: card, asset: asset)
			}
			if !matched.isEmpty {
				collectedFamilies.append(part)
				collectedBands.append(contentsOf: matched)
			}
		}
		families = collectedFamilies
		bands = collectedBands
	}

	func finishes(for watch: Device) -> [Finish] {
		watch.finishes.filter { availableAssets.contains(Self.caseAsset(watchID: watch.id, finishID: $0.id)) }
	}

	func filteredBands(familyID: String?, query: String) -> [WatchStudioBand] {
		let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
		return bands.filter { item in
			if let familyID, item.part.id != familyID { return false }
			guard !trimmed.isEmpty else { return true }
			return item.card.name.localizedStandardContains(trimmed)
				|| item.part.name.localizedStandardContains(trimmed)
				|| (item.card.release?.localizedStandardContains(trimmed) ?? false)
		}
	}
}
