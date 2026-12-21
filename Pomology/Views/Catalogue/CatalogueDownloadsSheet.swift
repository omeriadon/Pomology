import SwiftUI

/// Where the downloads are managed: each collection with its size on this device, to add or remove.
/// Updates arrive on their own, so there's nothing to check by hand.
struct CatalogueDownloadsSheet: View {
	@Environment(\.dismiss) private var dismiss

	private var store: CatalogueStore { .shared }

	var body: some View {
		NavigationStack {
			List {
				ForEach(CatalogueGroup.groups(of: store.collections)) { group in
					Section(group.title) {
						ForEach(group.collections) { collection in
							CatalogueCollectionRow(
								collection: collection,
								isDownloaded: Binding {
									store.selection.collections.contains(collection.id)
								} set: { isOn in
									store.setDownloaded(isOn, for: collection)
								},
								onDevice: store.usage[collection.id]
							)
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
			.navigationTitle("Downloads")
			.toolbarTitleDisplayMode(.inline)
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
