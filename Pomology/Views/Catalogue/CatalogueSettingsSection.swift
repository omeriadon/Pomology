import SwiftUI

/// The Downloads row in Settings, which opens the same sheet as the banner.
struct CatalogueSettingsSection: View {
	private var store: CatalogueStore { .shared }

	var body: some View {
		Section("Catalogue") {
			Button {
				store.showsDownloads = true
			} label: {
				HStack(spacing: 12) {
					Image(systemName: "square.and.arrow.down.fill")
						.font(.body.weight(.semibold))
						.foregroundStyle(Color.onAccent)
						.frame(width: 30, height: 30)
						.background {
							RoundedRectangle(cornerRadius: 8, style: .continuous)
								.fill(Color.appAccent.gradient)
						}
						.symbolEffect(.pulse, options: .repeat(.continuous), isActive: store.isBusy)
						.accessibilityHidden(true)
					VStack(alignment: .leading, spacing: 1) {
						Text("Downloads")
						Text(status)
							.font(.caption)
							.foregroundStyle(.secondary)
							.monospacedDigit()
					}
					Spacer(minLength: 8)
					Image(systemName: "chevron.right")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.tertiary)
						.accessibilityHidden(true)
				}
				.contentShape(.rect)
			}
			.buttonStyle(.plain)
			.accessibilityElement(children: .combine)
			.accessibilityHint("Choose what to download, and see how much space it takes")
		}
		.onAppear { store.updateUsage() }
	}

	private var status: String {
		if store.isBusy {
			return store.phase.title
		}
		if store.needsNewerApp {
			return "New data needs the latest version"
		}
		let total = store.usage.values.reduce(0, +)
		let count = store.manifest == nil
			? store.selection.collections.count
			: store.downloadItems.count { store.selection.collections.contains($0.id) }
		return "\(count) \(count == 1 ? "collection" : "collections"), \(total.formattedSize)"
	}
}
