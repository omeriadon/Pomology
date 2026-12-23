import SwiftUI

#if DEBUG
	/// Rebuilds the Spotlight index now, without waiting for a new build. Only in debug builds.
	@available(iOS 27.3, macOS 27.3, *)
	struct SpotlightDebugSection: View {
		@State private var status = ""

		var body: some View {
			Section("Debugging") {
				Button("Rebuild Spotlight index") {
					status = "Rebuilding…"
					Task.detached(priority: .utility) {
						do {
							let count = try await CatalogueIndexer.indexAll()
							await MainActor.run { status = "Indexed \(count) entities" }
						} catch {
							await MainActor.run { status = "Failed: \(error)" }
						}
					}
				}
				if !status.isEmpty {
					Text(status)
						.font(.footnote)
						.foregroundStyle(.secondary)
				}
			}
		}
	}
#endif
