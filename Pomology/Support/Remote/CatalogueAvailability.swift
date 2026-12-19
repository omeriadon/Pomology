import SwiftUI

extension View {
	/// Ensures the given catalogue collections are available — using offline downloads when present,
	/// fetching them on demand when online, or showing a clear offline empty state when neither is possible.
	func requiresCatalogue(_ collections: Set<String>, title: String) -> some View {
		modifier(CatalogueAvailabilityModifier(collections: collections, title: title))
	}
}

private struct CatalogueAvailabilityModifier: ViewModifier {
	let collections: Set<String>
	let title: String

	private var store: CatalogueStore { .shared }

	private var isReady: Bool {
		collections.isEmpty || store.hasLoaded(allOf: collections)
	}

	func body(content: Content) -> some View {
		Group {
			if isReady {
				content
			} else if store.isLoading(anyOf: collections) || store.isBusy {
				VStack(spacing: 12) {
					ProgressView()
					Text("Loading \(title)…")
						.font(.callout)
						.foregroundStyle(.secondary)
				}
				.frame(maxWidth: .infinity, maxHeight: .infinity)
			} else {
				ContentUnavailableView {
					Label("Catalogue Not Downloaded", systemImage: store.isOffline ? "wifi.slash" : "square.and.arrow.down")
				} description: {
					Text("Connect to the internet to browse \(title), or download it for offline use in Downloads.")
				} actions: {
					Button("Try Again", systemImage: "arrow.clockwise") {
						Task { await store.ensureAvailable(collections) }
					}
					.buttonStyle(.glass)
					Button("Downloads", systemImage: "square.and.arrow.down") {
						store.showsDownloads = true
					}
					.buttonStyle(.glass)
				}
			}
		}
		.task(id: collections) {
			await store.ensureAvailable(collections)
		}
	}
}
