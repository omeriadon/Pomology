import SwiftUI

/// A row that shows the device picked, and opens a searchable list of `devices` to pick another.
struct DevicePickerRow: View {
	let title: String
	@Binding var device: Device?
	let devices: [Device]
	@State private var isPicking = false

	var body: some View {
		Button {
			isPicking = true
		} label: {
			LabeledContent(title) {
				HStack(spacing: 6) {
					Text(device?.name ?? "Choose")
						.foregroundStyle(device == nil ? .secondary : .primary)
					Image(systemName: "chevron.up.chevron.down")
						.imageScale(.small)
						.foregroundStyle(.tertiary)
				}
			}
			.contentShape(.rect)
		}
		.buttonStyle(.plain)
		.sheet(isPresented: $isPicking) {
			DevicePickerSheet(devices: devices, selection: $device)
				.hidesTabBar()
		}
	}
}

private struct DevicePickerSheet: View {
	@Environment(\.dismiss) private var dismiss
	@Environment(\.catalogue) private var catalogue
	@State private var search = ""
	let devices: [Device]
	@Binding var selection: Device?

	private var results: [Device] {
		guard let scores = DeviceSearch.scores(for: devices, query: search, in: catalogue) else { return devices }
		return devices.filter { scores[$0.id] != nil }.sorted { (scores[$0.id] ?? 0) > (scores[$1.id] ?? 0) }
	}

	var body: some View {
		let results = results
		return NavigationStack {
			List {
				ForEach(results) { device in
					Button {
						selection = device
						dismiss()
					} label: {
						CatalogueRow(
							title: device.name,
							detail: device.year.map { String($0) },
							isOwned: false,
							isBookmarked: false
						) { _ in
							DeviceArt(device: device)
						}
					}
					.buttonStyle(.plain)
				}
			}
			.overlay {
				if results.isEmpty {
					ContentUnavailableView.search(text: search)
				}
			}
			.searchable(text: $search, prompt: Text("Name, chip, year or model"))
			.navigationTitle("Choose a Device")
			#if os(iOS)
				.navigationBarTitleDisplayMode(.inline)
			#endif
				.toolbar {
					ToolbarItem(placement: .cancellationAction) {
						Button("Cancel") { dismiss() }
					}
				}
		}
		#if os(macOS)
		.frame(minWidth: 440, minHeight: 560)
		#endif
	}
}
