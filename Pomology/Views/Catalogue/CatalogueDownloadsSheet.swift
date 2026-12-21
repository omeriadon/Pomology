import SwiftUI

/// Where the downloads are managed: each collection with its size on this device, to add or remove.
/// Updates arrive on their own, so there's nothing to check by hand.
struct CatalogueDownloadsSheet: View {
	@Environment(\.dismiss) private var dismiss

	private var store: CatalogueStore { .shared }

	var body: some View {
		NavigationStack {
			List {
				ForEach(store.downloadGroups) { group in
					if let title = group.title {
						Section(title) {
							rows(for: group.items)
						}
					} else {
						Section {
							rows(for: group.items)
						}
					}
				}

				storage
			}
			.scrollContentBackground(.hidden)
			.scrollEdgeEffectStyle(.soft, for: .all)
			.safeAreaInset(edge: .bottom, spacing: 0) {
				CatalogueProgressInset()
			}
			.toolbarTitleView("Downloads")
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button(role: .cancel) { dismiss() } label: {
						Image(systemName: "xmark")
					}
					.accessibilityLabel("Close")
				}
			}
		}
		.task {
			store.updateUsage()
			if store.manifest == nil {
				await store.loadManifest()
			}
		}
		// With nothing left, the chooser takes over.
		.onChange(of: store.needsChoice) { _, needsChoice in
			if needsChoice {
				dismiss()
			}
		}
		#if os(macOS)
		.frame(minWidth: 480, minHeight: 620)
		#endif
	}

	private func rows(for items: [CatalogueDownloadItem]) -> some View {
		ForEach(items) { item in
			CatalogueCollectionRow(
				item: item,
				isDownloaded: Binding {
					store.selection.collections.contains(item.id)
				} set: { isOn in
					store.setDownloaded(isOn, for: item)
				},
				onDevice: item.onDevice(in: store.usage)
			)
		}
	}

	private var storage: some View {
		Section("Storage") {
			LabeledContent {
				Text(store.usage.values.reduce(0, +).formattedSize)
					.monospacedDigit()
					.contentTransition(.numericText(value: Double(store.usage.values.reduce(0, +))))
			} label: {
				Label("Downloaded Content", systemImage: "internaldrive")
			}
		}
		.animation(.smooth, value: store.usage)
	}
}
