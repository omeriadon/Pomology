import SwiftUI

/// Where the downloads are managed: each collection with its size on this device, to add or remove.
/// Updates arrive on their own, or pull to refresh to recheck now.
struct CatalogueDownloadsView: View {
	@Environment(\.dismiss) private var dismiss
	var showsCloseButton = false

	private var store: CatalogueStore { .shared }

	var body: some View {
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
		.navigationTitle("Downloads")
		.toolbarTitleView("Downloads")
		.revealsRows(on: .downloads)
		.toolbar {
			if showsCloseButton {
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
		.refreshable {
			if store.selection.isEmpty {
				await store.loadManifest()
			} else {
				await store.refreshAndWait(requested: true)
			}
		}
		// With nothing left, the chooser takes over.
		.onChange(of: store.needsChoice) { _, needsChoice in
			if needsChoice, showsCloseButton {
				dismiss()
			}
		}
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
			.findable(.download(item.id))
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
			.findable(.storage)
		}
		.animation(.smooth, value: store.usage)
	}
}

/// Sheet wrapper used when tapping the floating download banner.
struct CatalogueDownloadsSheet: View {
	var body: some View {
		NavigationStack {
			CatalogueDownloadsView(showsCloseButton: true)
		}
		#if os(macOS)
		.frame(minWidth: 480, minHeight: 620)
		#endif
	}
}
