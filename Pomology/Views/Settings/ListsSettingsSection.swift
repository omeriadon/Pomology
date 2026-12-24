import Defaults
import SwiftUI

struct ListsSettingsSection: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(\.catalogue) private var catalogue
	@Default(.listImageSize) private var listImageSize
	/// Kept in `@State` so toggling animates the `Form` rows directly without an unanimated `Defaults` publisher tick snapping the cell height.
	@State private var showsCombined = Defaults[.combineVariants]

	var body: some View {
		let variants = previewVariants
		let currentID = catalogue.currentDevice?.id
		Section("Lists") {
			LabeledContent("Image Size") {
				Picker("Image Size", selection: $listImageSize) {
					ForEach(ListImageSize.allCases) { Text($0.title).tag($0) }
				}
				.labelsHidden()
				.pickerStyle(.segmented)
				.fixedSize()
			}
			.findable(.imageSize)
			SettingsToggle(String(localized: "Combine Variants"), isOn: combineVariantsBinding)
				.findable(.combineVariants)

			if let first = variants.first {
				let groupName = first.variantGroup?.name ?? first.name
				PreviewPrimaryRow(
					device: first,
					title: showsCombined ? groupName : first.name,
					detail: showsCombined
						? "\(variants.count) variants"
						: (first.id == currentID ? "This Device" : nil)
				)
				.animation(reduceMotion ? nil : .smooth(duration: 0.2), value: listImageSize)

				if !showsCombined {
					ForEach(variants.dropFirst()) { variant in
						CatalogueRow(
							title: variant.name,
							detail: variant.id == currentID ? "This Device" : nil
						) { _ in
							DeviceArt(device: variant)
						}
						.animation(reduceMotion ? nil : .smooth(duration: 0.2), value: listImageSize)
					}
				}
			}
			if let band = previewBand {
				CatalogueRow(title: band.name, detail: band.part.name) { _ in
					BandPhoto(asset: band.image, colour: band.colour)
				}
				.animation(reduceMotion ? nil : .smooth(duration: 0.2), value: listImageSize)
			}
		}
		.onAppear {
			showsCombined = Defaults[.combineVariants]
		}
	}

	private var combineVariantsBinding: Binding<Bool> {
		Binding {
			showsCombined
		} set: { newValue in
			Defaults[.combineVariants] = newValue
			withAnimation(reduceMotion ? nil : .snappy(duration: 0.28)) {
				showsCombined = newValue
			}
		}
	}

	private var previewVariants: [Device] {
		if let current = catalogue.currentDevice {
			let group = catalogue.variants(of: current)
			if group.count == 2 { return group }
		}
		let preferred = catalogue.variants(inGroup: "iphone-17-pro-group")
		if preferred.count > 1 { return preferred }
		if let device = catalogue.devices.first(where: { catalogue.variants(of: $0).count == 2 }) {
			return catalogue.variants(of: device)
		}
		return catalogue.currentDevice.map { [$0] } ?? Array(catalogue.devices.prefix(1))
	}

	private var previewBand: Band? {
		catalogue.parts(.band).lazy.flatMap(\.bands).first { $0.image != nil }
	}
}

/// Matches `CatalogueRow` while keeping the artwork and primary title view stable as the inline variant count appears and disappears.
private struct PreviewPrimaryRow: View {
	@Default(.listImageSize) private var imageSize
	let device: Device
	let title: String
	let detail: String?

	var body: some View {
		let side = imageSize.length
		HStack(spacing: 14) {
			DeviceArt(device: device)
				.padding(imageSize.artInset)
				.frame(width: side, height: side)
				.clipShape(.rect(cornerRadius: imageSize.cornerRadius, style: .continuous))
			HStack(alignment: .firstTextBaseline, spacing: 8) {
				Text(title)
					.font(.headline)
					.lineLimit(1)
				if let detail {
					Text(detail)
						.font(.caption)
						.foregroundStyle(.secondary)
						.lineLimit(1)
						.transition(.opacity)
				}
			}
			Spacer(minLength: 0)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.contentShape(.rect)
	}
}
