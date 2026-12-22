import SwiftUI

/// Two columns of something to pick from, in a sheet with its own title and close button.
struct TwoColumnSheet<Cells: View>: View {
	@Environment(\.dismiss) private var dismiss
	let title: String
	var subtitle: String?
	@ViewBuilder let cells: Cells

	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(alignment: .leading, spacing: 16) {
					if let subtitle {
						Text(subtitle)
							.font(.subheadline)
							.foregroundStyle(.secondary)
					}
					LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: 2), spacing: 18) {
						cells
					}
				}
				.padding(20)
			}
			.navigationTitle(title)
			.toolbarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button(role: .close) { dismiss() }
				}
			}
		}
		.hidesTabBar()
		#if os(macOS)
			.frame(minWidth: 480, idealWidth: 560, minHeight: 560, idealHeight: 680)
		#endif
	}
}
