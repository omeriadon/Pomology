import CoreGraphics
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

// Share cards are drawn in one go by ImageRenderer, so everything on them has to be ready at once:
// photos come from the asset packs or the photo cache, never from the network.

/// How a share card looks. Picked in the share sheet, apart from the app's own appearance.
enum ShareCardStyle: String, CaseIterable, Identifiable {
	case light
	case dark

	var id: Self { self }

	var title: String {
		switch self {
			case .light: "Light"
			case .dark: "Dark"
		}
	}

	var colorScheme: ColorScheme {
		switch self {
			case .light: .light
			case .dark: .dark
		}
	}
}

/// The size every card is drawn at. 4:5 suits most places people post photos.
enum ShareCardLayout {
	static let size = CGSize(width: 400, height: 500)
	/// 1200 by 1500 pixels.
	static let scale: CGFloat = 3
}

/// A drawn card, ready for the share sheet as a PNG.
nonisolated struct ShareCardImage: Transferable, Sendable {
	let png: Data
	let fileName: String

	static var transferRepresentation: some TransferRepresentation {
		DataRepresentation(exportedContentType: .png) { card in
			card.png
		}
		.suggestedFileName { card in
			card.fileName
		}
	}
}

enum ShareCardRenderer {
	/// Draws a card, and returns it as a picture for the preview and as PNG data for sharing.
	static func render(_ card: some View, named name: String) -> (preview: CGImage, image: ShareCardImage)? {
		let renderer = ImageRenderer(content: card)
		renderer.scale = ShareCardLayout.scale
		renderer.isOpaque = true
		guard let cgImage = renderer.cgImage, let png = pngData(from: cgImage) else { return nil }
		return (cgImage, ShareCardImage(png: png, fileName: name))
	}

	private static func pngData(from image: CGImage) -> Data? {
		let data = NSMutableData()
		guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
		CGImageDestinationAddImage(destination, image, nil)
		guard CGImageDestinationFinalize(destination) else { return nil }
		return data as Data
	}
}

// MARK: Pieces

/// The background, padding and footer every share card has.
struct ShareCardFrame<Content: View>: View {
	let style: ShareCardStyle
	@ViewBuilder var content: () -> Content

	var body: some View {
		VStack(alignment: .leading, spacing: 0) {
			content()
			Spacer(minLength: 12)
			footer
		}
		.padding(28)
		.frame(width: ShareCardLayout.size.width, height: ShareCardLayout.size.height, alignment: .topLeading)
		.background(background)
		// The same text size for everyone, so a card always fits its frame.
		.dynamicTypeSize(.large)
		.environment(\.colorScheme, style.colorScheme)
	}

	private var background: some View {
		ZStack {
			style == .dark ? Color(white: 0.07) : Color.white
			LinearGradient(
				colors: [.appAccent.opacity(style == .dark ? 0.32 : 0.18), .appAccent.opacity(0)],
				startPoint: .top,
				endPoint: .center
			)
		}
	}

	private var footer: some View {
		HStack(spacing: 6) {
			Image(systemName: "leaf.fill")
				.foregroundStyle(Color.appAccent)
			Text("Pomology")
				.fontWeight(.semibold)
		}
		.font(.footnote)
		.foregroundStyle(.secondary)
		.frame(maxWidth: .infinity, alignment: .trailing)
	}
}

/// A device photo that's ready at once, or its symbol when the app doesn't have the photo yet.
struct ShareCardPhoto: View {
	let device: Device
	let finish: Finish?

	var body: some View {
		let image = finish.flatMap { device.image(for: $0.name) } ?? device.images?.first
		if let asset = image?.asset {
			Image(catalogueAsset: asset)
				.resizable()
				.scaledToFit()
		} else if let url = image?.value, let photo = ImageStore.shared.image(for: url) {
			Image(decorative: photo, scale: 1)
				.resizable()
				.scaledToFit()
		} else {
			Image(systemName: device.artSymbol)
				.resizable()
				.scaledToFit()
				.foregroundStyle(.secondary)
				.padding(24)
		}
	}
}

// MARK: Device

/// One device: its photo, name and six known specs.
struct DeviceShareCard: View {
	let device: Device
	let finish: Finish?
	let style: ShareCardStyle
	let catalogue: Catalogue
	let formatter: SpecFormatter

	var body: some View {
		ShareCardFrame(style: style) {
			ShareCardPhoto(device: device, finish: finish)
				.frame(maxWidth: .infinity)
				.frame(height: 190)
			VStack(alignment: .leading, spacing: 4) {
				Text(device.name)
					.font(.system(size: 28, weight: .bold, design: .rounded))
					.lineLimit(2)
					.minimumScaleFactor(0.7)
				Text(subtitle)
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
			.padding(.top, 18)
			facts
				.padding(.top, 18)
		}
	}

	/// Such as "iPhone 15 Pro, Natural Titanium, 2023".
	private var subtitle: String {
		var parts: [String] = []
		if let family = device.deviceCategory?.familyTitle(device.line) {
			parts.append(family)
		}
		if let finish, device.finishes.count > 1 {
			parts.append(finish.name)
		}
		if let year = device.year {
			parts.append(String(year))
		}
		return parts.joined(separator: ", ")
	}

	/// The launch price first when it's known, then one spec from each section.
	private var factRows: [SpecRow] {
		let price = catalogue.rows(for: device).first { $0.property.key == "launchPrice" && $0.isKnown }
		let others = KeyFacts.rows(for: device, in: catalogue, limit: price == nil ? 6 : 5)
		return [price].compactMap(\.self) + others
	}

	private var facts: some View {
		let rows = factRows
		return Grid(alignment: .topLeading, horizontalSpacing: 20, verticalSpacing: 14) {
			ForEach(Array(stride(from: 0, to: rows.count, by: 2)), id: \.self) { start in
				GridRow {
					ForEach(rows[start ..< min(start + 2, rows.count)]) { row in
						fact(row)
					}
				}
			}
		}
	}

	private func fact(_ row: SpecRow) -> some View {
		VStack(alignment: .leading, spacing: 2) {
			Text(row.label)
				.font(.caption)
				.foregroundStyle(.secondary)
				.lineLimit(1)
			formatter.text(row)
				.font(.callout.weight(.semibold))
				.lineLimit(2)
				.minimumScaleFactor(0.8)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}

// MARK: Comparison

/// The specs a comparison card shows: simple ones that differ, one from each section first, in the app's order.
enum ShareCardComparison {
	struct Line: Identifiable {
		let id: String
		let label: String
		let rows: [SpecRow?]
		/// Which devices have the better value. Empty for a tie or when there's no better.
		let best: Set<Int>
	}

	/// `hiddenSpecs` are property keys the comparison has hidden, which the card leaves out too.
	static func lines(for devices: [Device], in catalogue: Catalogue, limit: Int, hiddenSpecs: Set<String> = []) -> [Line] {
		var order: [String] = []
		var samples: [String: SpecRow] = [:]
		for device in devices {
			for row in catalogue.rows(for: device) where samples[row.id] == nil && !hiddenSpecs.contains(row.property.key) {
				order.append(row.id)
				samples[row.id] = row
			}
		}
		let sectionIndex = Dictionary(uniqueKeysWithValues: catalogue.sections.enumerated().map { ($1.id, $0) })
		let sorted = order.enumerated()
			.compactMap { position, id in samples[id].map { (position, $0) } }
			.sorted { lhs, rhs in
				let left = sectionIndex[lhs.1.property.section] ?? .max
				let right = sectionIndex[rhs.1.property.section] ?? .max
				return left == right ? lhs.0 < rhs.0 : left < right
			}
			.map(\.1)
		let differing = sorted
			.filter { $0.property.level == .simple }
			.compactMap { sample in line(for: sample, devices: devices, in: catalogue) }
		var seen = Set<String>()
		var picked = differing.filter { line in
			guard let section = samples[line.id]?.property.section else { return false }
			return seen.insert(section).inserted
		}
		if picked.count < limit {
			picked += differing.filter { line in !picked.contains { $0.id == line.id } }
		}
		let chosen = Set(picked.prefix(limit).map(\.id))
		return differing.filter { chosen.contains($0.id) }
	}

	/// A line when at least two devices have known values that differ.
	private static func line(for sample: SpecRow, devices: [Device], in catalogue: Catalogue) -> Line? {
		let rows = devices.map { catalogue.row(sample.id, for: $0) }
		let known = rows.compactMap(\.self).filter(\.isKnown)
		guard known.count >= 2 else { return nil }
		let values = Set(known.map { [$0.value.description, $0.spec?.variant ?? ""] })
		guard values.count > 1 else { return nil }
		return Line(id: sample.id, label: sample.label, rows: rows, best: best(in: rows, property: sample.property))
	}

	private static func best(in rows: [SpecRow?], property: Property) -> Set<Int> {
		guard let better = property.better else { return [] }
		let ranks = rows.enumerated().compactMap { index, row in row?.rank.map { (index, $0) } }
		guard let low = ranks.map(\.1).min(), let high = ranks.map(\.1).max(), low != high else { return [] }
		let target = better == .higher ? high : low
		return Set(ranks.filter { $0.1 == target }.map(\.0))
	}
}

/// Two or three devices side by side, with the specs that differ.
struct CompareShareCard: View {
	let devices: [Device]
	let style: ShareCardStyle
	let catalogue: Catalogue
	let formatter: SpecFormatter
	/// Property keys hidden in the saved comparison this card is of. Empty for one that isn't saved.
	var hiddenSpecs: Set<String> = []

	var body: some View {
		let lines = ShareCardComparison.lines(for: devices, in: catalogue, limit: devices.count > 2 ? 5 : 6, hiddenSpecs: hiddenSpecs)
		ShareCardFrame(style: style) {
			HStack(alignment: .top, spacing: 12) {
				ForEach(devices) { device in
					VStack(spacing: 8) {
						ShareCardPhoto(device: device, finish: device.finishes.first)
							.frame(height: devices.count > 2 ? 90 : 110)
						Text(device.name)
							.font(.subheadline.weight(.semibold))
							.multilineTextAlignment(.center)
							.lineLimit(2)
							.minimumScaleFactor(0.8)
					}
					.frame(maxWidth: .infinity)
				}
			}
			if lines.isEmpty {
				Text("No differences in the main specs")
					.font(.callout)
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity)
					.padding(.top, 28)
			} else {
				VStack(spacing: 12) {
					ForEach(lines) { line in
						lineView(line)
					}
				}
				.padding(.top, 20)
			}
		}
	}

	private func lineView(_ line: ShareCardComparison.Line) -> some View {
		VStack(spacing: 3) {
			Text(line.label)
				.font(.caption)
				.foregroundStyle(.secondary)
				.lineLimit(1)
			HStack(alignment: .firstTextBaseline, spacing: 12) {
				ForEach(Array(line.rows.enumerated()), id: \.offset) { index, row in
					let isBest = line.best.contains(index)
					HStack(alignment: .firstTextBaseline, spacing: 3) {
						// A symbol as well as weight, so it doesn't rely on colour.
						if isBest {
							Image(systemName: "checkmark.circle.fill")
								.imageScale(.small)
								.foregroundStyle(.green)
						}
						formatter.text(row)
							.fontWeight(isBest ? .semibold : .regular)
							.foregroundStyle(row?.isKnown == true ? .primary : .tertiary)
							.multilineTextAlignment(.center)
							.lineLimit(2)
							.minimumScaleFactor(0.8)
					}
					.font(.footnote)
					.frame(maxWidth: .infinity)
				}
			}
		}
	}
}
