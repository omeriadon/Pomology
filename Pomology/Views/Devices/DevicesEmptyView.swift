import SwiftUI

struct DevicesEmptyView: View {
	let isFiltering: Bool
	let clearFilters: () -> Void

	var body: some View {
		ContentUnavailableView {
			Label("No Devices", systemImage: "magnifyingglass")
		} description: {
			Text("Nothing matches your search and filters.")
		} actions: {
			if isFiltering { Button("Clear Filters", action: clearFilters) }
		}
	}
}
