import SwiftUI

/// A row on the Search screen: artwork, title and an optional note. It's separate from `CatalogueRow`, so changing it
/// leaves every other list alone.
struct HubRow<Art: View>: View {
	private let side: CGFloat = 32
	private let inset: CGFloat = 2

	let title: String
	var detail: String?
	var isOwned = false
	var isBookmarked = false
	/// Given the side length to draw the artwork at.
	@ViewBuilder let art: (CGFloat) -> Art

	var body: some View {
		let artSide = side - inset * 2
		HStack(spacing: 14) {
			art(artSide)
				.frame(width: artSide, height: artSide)
				.clipShape(.rect(cornerRadius: artSide * 0.22, style: .continuous))
				.padding(inset)
			VStack(alignment: .leading, spacing: 2) {
				HStack(spacing: 6) {
					Text(title)
						.font(.headline)
						.lineLimit(2)
					SavedMarks(isOwned: isOwned, isBookmarked: isBookmarked)
				}
				if let detail {
					Text(detail)
						.font(.caption)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
			}
			Spacer(minLength: 0)
		}
		.padding(.vertical, 8)
		.frame(maxWidth: .infinity, alignment: .leading)
		.contentShape(.rect)
	}
}

/// A device, or a group of its variants, as a row on the Search screen.
struct HubDeviceRow: View {
	@Environment(\.catalogue) private var catalogue
	@Environment(SavedLibrary.self) private var saved
	let entry: DeviceEntry

	var body: some View {
		let device = entry.primary
		let currentDeviceID = catalogue.currentDevice?.id
		let isCurrent = entry.variants.contains { $0.id == currentDeviceID }
		RouteLink(route: .device(device.id)) {
			HubRow(
				title: entry.title,
				detail: isCurrent ? "This Device" : (entry.isCombined ? "\(entry.variants.count) variants" : nil),
				isOwned: entry.variants.contains { saved.isOwned($0, currentDeviceID: currentDeviceID) },
				isBookmarked: entry.variants.contains { saved.isBookmarked($0) }
			) { _ in
				DeviceArt(device: device)
			}
		}
		.modifier(DeviceRowActions(entry: entry))
	}
}
