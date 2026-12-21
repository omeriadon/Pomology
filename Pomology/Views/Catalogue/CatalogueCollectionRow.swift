import SwiftUI

/// Collections under one heading, such as Devices.
struct CatalogueGroup: Identifiable {
	let title: String
	let collections: [RemoteCatalogue.Collection]

	var id: String { title }

	/// In the order the server lists them.
	static func groups(of collections: [RemoteCatalogue.Collection]) -> [CatalogueGroup] {
		var order: [String] = []
		var byGroup: [String: [RemoteCatalogue.Collection]] = [:]
		for collection in collections {
			if byGroup[collection.group] == nil {
				order.append(collection.group)
			}
			byGroup[collection.group, default: []].append(collection)
		}
		return order.map { CatalogueGroup(title: $0, collections: byGroup[$0] ?? []) }
	}
}

/// One collection: whether it's downloaded and how big it is.
struct CatalogueCollectionRow: View {
	let collection: RemoteCatalogue.Collection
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
					Text(collection.title)
					Text(detail)
						.font(.caption)
						.foregroundStyle(.secondary)
						.monospacedDigit()
				}
			}
		}
		.toggleAccent()
		.accessibilityLabel(collection.title)
		.accessibilityValue(isDownloaded ? "Downloaded" : "Not downloaded")
		.accessibilityHint(detail)
	}

	@ViewBuilder private var icon: some View {
		switch collection.id {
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
				Image(systemName: collection.symbol)
		}
	}

	private var detail: String {
		if let onDevice, onDevice > 0 {
			return onDevice.formattedSize
		}
		return Int64(collection.data.bytes + collection.photos.bytes + (collection.models?.bytes ?? 0)).formattedSize
	}
}

extension Int64 {
	/// File size with uppercase units (`KB`, `MB`, `GB`).
	var formattedSize: String {
		formatted(.byteCount(style: .file)).replacingOccurrences(of: "kB", with: "KB")
	}
}
