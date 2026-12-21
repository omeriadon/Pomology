import SwiftUI

/// One row in Downloads: a single collection, or linked collections toggled together (such as Hardware).
struct CatalogueDownloadItem: Identifiable, Hashable {
	let id: String
	let title: String
	let symbol: String
	let collectionIDs: Set<String>
	let estimatedBytes: Int64

	func onDevice(in usage: [String: Int64]) -> Int64? {
		let total = collectionIDs.reduce(Int64(0)) { $0 + (usage[$1] ?? 0) }
		return total > 0 ? total : nil
	}
}

/// A section of download rows. Only Wallpapers carries a heading; Hardware & Software and everything else are unlabelled.
struct CatalogueGroup: Identifiable {
	let id: String
	let title: String?
	let items: [CatalogueDownloadItem]

	/// Collections bundled into another row when an older manifest still lists them separately.
	nonisolated static let linkedIDs: [String: [String]] = [
		"devices": ["accessories", "components"],
		"systems": ["betas"],
	]

	private static let titleOverrides: [String: String] = [
		"devices": "Hardware",
		"systems": "Software",
	]

	private static let primaryOrder = ["devices", "systems"]

	/// Groups collections into Hardware & Software, everything else, and Wallpapers.
	static func groups(of collections: [RemoteCatalogue.Collection]) -> [CatalogueGroup] {
		let byID = Dictionary(collections.map { ($0.id, $0) }) { first, _ in first }
		let absorbed = Set(linkedIDs.flatMap { parent, children in
			byID[parent] != nil ? children : []
		})

		var primary: [CatalogueDownloadItem] = []
		var other: [CatalogueDownloadItem] = []
		var wallpapers: [CatalogueDownloadItem] = []

		for collection in collections where !absorbed.contains(collection.id) {
			let linked = (linkedIDs[collection.id] ?? []).compactMap { byID[$0] }
			let bundled = [collection] + linked
			let item = CatalogueDownloadItem(
				id: collection.id,
				title: titleOverrides[collection.id] ?? collection.title,
				symbol: collection.symbol,
				collectionIDs: Set(bundled.map(\.id)),
				estimatedBytes: bundled.reduce(Int64(0)) {
					$0 + Int64($1.data.bytes + $1.photos.bytes + ($1.models?.bytes ?? 0))
				}
			)

			if primaryOrder.contains(collection.id) {
				primary.append(item)
			} else if collection.group == "Wallpapers" {
				wallpapers.append(item)
			} else {
				other.append(item)
			}
		}

		primary.sort {
			(primaryOrder.firstIndex(of: $0.id) ?? .max) < (primaryOrder.firstIndex(of: $1.id) ?? .max)
		}

		return [
			CatalogueGroup(id: "primary", title: nil, items: primary),
			CatalogueGroup(id: "other", title: nil, items: other),
			CatalogueGroup(id: "wallpapers", title: "Wallpapers", items: wallpapers),
		].filter { !$0.items.isEmpty }
	}
}

/// One download row: whether it's downloaded and how big it is.
struct CatalogueCollectionRow: View {
	let item: CatalogueDownloadItem
	@Binding var isDownloaded: Bool
	/// What it takes on this device, shown in Downloads once it's there.
	let onDevice: Int64?

	var body: some View {
		Toggle(isOn: $isDownloaded) {
			HStack(spacing: 12) {
				ZStack {
					RoundedRectangle(cornerRadius: 9, style: .continuous)
						.fill(.quaternary)
					RoundedRectangle(cornerRadius: 9, style: .continuous)
						.fill(Color.appAccent.gradient)
						.opacity(isDownloaded ? 1 : 0)
					icon
						.font(.body.weight(.semibold))
						.foregroundStyle(.secondary)
						.opacity(isDownloaded ? 0 : 1)
					icon
						.font(.body.weight(.semibold))
						.foregroundStyle(Color.onAccent)
						.opacity(isDownloaded ? 1 : 0)
				}
				.frame(width: 34, height: 34)
				.animation(.easeInOut(duration: 0.2), value: isDownloaded)
				.accessibilityHidden(true)
				VStack(alignment: .leading, spacing: 1) {
					Text(item.title)
					Text(detail)
						.font(.caption)
						.foregroundStyle(.secondary)
						.monospacedDigit()
				}
			}
		}
		.toggleAccent()
		.accessibilityLabel(item.title)
		.accessibilityValue(isDownloaded ? "Downloaded" : "Not downloaded")
		.accessibilityHint(detail)
	}

	@ViewBuilder private var icon: some View {
		switch item.id {
			case "bands":
				Image(Part.Kind.bandPicture)
					.resizable()
					.scaledToFit()
					.frame(width: 20, height: 20)
			case "models":
				Image("spatial")
			case "systems":
				Image(systemName: "app")
			case "wallpapers-system":
				let major = min(max(ProcessInfo.processInfo.operatingSystemVersion.majorVersion, 1), 50)
				Image(systemName: "\(major).square")
			default:
				Image(systemName: item.symbol)
		}
	}

	private var detail: String {
		if let onDevice, onDevice > 0 {
			return onDevice.formattedSize
		}
		return item.estimatedBytes.formattedSize
	}
}

extension Int64 {
	/// File size with uppercase units (`KB`, `MB`, `GB`).
	var formattedSize: String {
		formatted(.byteCount(style: .file)).replacingOccurrences(of: "kB", with: "KB")
	}
}
