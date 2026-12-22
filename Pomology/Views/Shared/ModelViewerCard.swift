import QuickLook
import SwiftUI

/// A card on device and part pages that opens the official 3D model (with AR room placement on supported iPhones and iPads).
/// When there's a model for each colour, it opens a sheet to pick one from.
struct ModelViewerCard: View {
	let title: String
	let subtitle: String?
	let options: [CatalogueModels.Option]
	/// The photo for a finish, or the main one when that finish has none.
	let photo: (String) -> String?

	@State private var isPicking = false
	@State private var opener = ModelOpener()

	init(device: Device, variants: [Device] = []) {
		if let resolved = CatalogueModels.resolved(for: device, variants: variants) {
			let source = resolved.device
			title = resolved.variantLabel == nil ? device.name : source.name
			subtitle = resolved.variantLabel.map { "Showing the \($0) variant" }
			options = resolved.options
			photo = { finish in
				if resolved.variantLabel == nil {
					device.image(for: finish)?.asset ?? source.image(for: finish)?.asset ?? device.imageAsset ?? source.imageAsset
				} else {
					source.image(for: finish)?.asset ?? source.imageAsset
				}
			}
		} else {
			title = device.name
			subtitle = nil
			options = []
			photo = { device.image(for: $0)?.asset ?? device.imageAsset }
		}
	}

	init(part: Part) {
		title = part.name
		subtitle = nil
		options = CatalogueModels.options(for: part)
		photo = { finish in part.images?.first { $0.finish == finish }?.asset ?? part.imageAsset }
	}

	private var photos: [String] {
		options.compactMap { photo($0.label) }.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
	}

	var body: some View {
		if let first = options.first {
			ShowcaseCard(title: "View in 3D", subtitle: subtitle, isLoading: !isPicking && opener.loadingID != nil) {
				if options.count == 1 {
					opener.open(first, named: title)
				} else {
					isPicking = true
				}
			} pictures: {
				ForEach(photos.prefix(ShowcasePicture.limit), id: \.self) { ShowcasePicture(asset: $0) }
			}
			.modifier(ModelPreview(opener: opener, isActive: !isPicking))
			.sheet(isPresented: $isPicking) {
				TwoColumnSheet(title: "View in 3D", subtitle: subtitle) {
					ForEach(options) { option in
						ModelCell(option: option, photo: photo(option.label), isLoading: opener.loadingID == option.id) {
							opener.open(option, named: "\(title) — \(option.label)")
						}
					}
				}
				.modifier(ModelPreview(opener: opener, isActive: isPicking))
			}
		}
	}
}

/// Fetches a model, then holds its file while Quick Look shows it.
@MainActor @Observable private final class ModelOpener {
	var url: URL?
	private(set) var loadingID: String?

	func open(_ option: CatalogueModels.Option, named name: String) {
		guard loadingID == nil else { return }
		loadingID = option.id
		Task {
			let file = await CatalogueModels.file(for: option.entry, displayName: name)
			loadingID = nil
			if let file { url = file }
		}
	}
}

/// Quick Look opens over the sheet while that's up, and over the page otherwise.
private struct ModelPreview: ViewModifier {
	@Bindable var opener: ModelOpener
	let isActive: Bool

	func body(content: Content) -> some View {
		#if os(iOS)
			content.background {
				ModelQuickLookHost(url: isActive ? opener.url : nil) { opener.url = nil }
			}
		#else
			content.quickLookPreview(Binding { isActive ? opener.url : nil } set: { opener.url = $0 })
		#endif
	}
}

private struct ModelCell: View {
	let option: CatalogueModels.Option
	let photo: String?
	let isLoading: Bool
	let open: () -> Void

	var body: some View {
		Button(action: open) {
			VStack(spacing: 8) {
				Color.clear
					.aspectRatio(0.9, contentMode: .fit)
					.overlay {
						if let photo {
							CatalogueImage(photo).padding(12)
						} else {
							Image(systemName: "view.3d").font(.largeTitle).foregroundStyle(.secondary)
						}
					}
					.opacity(isLoading ? 0.4 : 1)
					.overlay { if isLoading { ProgressView() } }
				Text(option.label)
					.font(.subheadline.weight(.medium))
					.lineLimit(1)
			}
			.contentShape(.rect)
		}
		.buttonStyle(.plain)
		.accessibilityLabel("View \(option.label) in 3D")
	}
}
