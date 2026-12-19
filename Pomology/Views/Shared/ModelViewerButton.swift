import QuickLook
import SwiftUI

/// Toolbar button on device and part pages to view the official 3D model (with AR room placement on supported iPhones and iPads).
struct ModelViewerButton: View {
	let title: String
	let options: [CatalogueModels.Option]

	@State private var isLoading = false
	@State private var previewURL: URL?

	init(device: Device) {
		title = device.name
		options = CatalogueModels.options(for: device)
	}

	init(part: Part) {
		title = part.name
		options = CatalogueModels.options(for: part)
	}

	var body: some View {
		Group {
			if options.count == 1, let only = options.first {
				Button {
					open(only)
				} label: {
					label
				}
				.disabled(isLoading)
				.help("View in 3D")
				.accessibilityLabel("View \(title) in 3D")
			} else if options.count > 1 {
				Menu {
					ForEach(options) { option in
						Button(option.label) {
							open(option)
						}
					}
				} label: {
					label
				}
				.disabled(isLoading)
				.help("View in 3D")
				.accessibilityLabel("View \(title) in 3D")
			}
		}
		#if os(iOS)
		.background {
			ModelQuickLookHost(url: previewURL) {
				previewURL = nil
			}
		}
		#else
		.quickLookPreview($previewURL)
		#endif
	}

	@ViewBuilder private var label: some View {
		if isLoading {
			ProgressView()
				.controlSize(.small)
		} else {
			Image("spatial")
		}
	}

	private func open(_ option: CatalogueModels.Option) {
		guard !isLoading else { return }
		isLoading = true
		let displayName = options.count > 1 ? "\(title) — \(option.label)" : title
		Task {
			let url = await CatalogueModels.file(for: option.entry, displayName: displayName)
			isLoading = false
			if let url {
				previewURL = url
			}
		}
	}
}
