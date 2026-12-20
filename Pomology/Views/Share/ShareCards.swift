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
		// Transparent outside rounded corners, so a card's picture keeps them.
		renderer.isOpaque = false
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
		ShareCardFooter()
	}
}

/// The app's icon and name, in the bottom right of every card.
struct ShareCardFooter: View {
	var large = false

	var body: some View {
		HStack(spacing: large ? 8 : 6) {
			Image("Icon")
				.resizable()
				.scaledToFit()
				.frame(width: large ? 26 : 18, height: large ? 26 : 18)
				.clipShape(.rect(cornerRadius: large ? 6 : 4, style: .continuous))
			Text("Pomology")
				.fontWeight(.semibold)
		}
		.font(.system(large ? .callout : .footnote, design: .monospaced))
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

/// One device: its photo on a white top third, and its name, colour and year on a solid black base.
/// It's always this look, so it ignores the appearance the share sheet would otherwise offer.
struct DeviceShareCard: View {
	let device: Device
	let finish: Finish?

	var body: some View {
		VStack(spacing: 0) {
			ShareCardPhoto(device: device, finish: finish)
				.padding(20)
				.frame(maxWidth: .infinity)
				.frame(height: ShareCardLayout.size.height * 0.45)
				.background(Color.white)
				// The photo is the light version, whatever the app's appearance.
				.environment(\.colorScheme, .light)
			VStack(alignment: .leading, spacing: 8) {
				Text(device.name)
					.font(.system(size: 30, weight: .bold, design: .monospaced))
					.lineLimit(3)
				VStack(alignment: .leading, spacing: 2) {
					if let finish {
						Text(finish.name)
					}
					if let releaseLine {
						Text(releaseLine)
					}
				}
				.font(.system(.body, design: .monospaced))
				.foregroundStyle(.secondary)
				.lineLimit(1)
				Spacer(minLength: 12)
				ShareCardFooter(large: true)
			}
			.foregroundStyle(.white)
			.padding(28)
			.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
			.background(Color.black)
			.environment(\.colorScheme, .dark)
		}
		.frame(width: ShareCardLayout.size.width, height: ShareCardLayout.size.height)
		.clipShape(.rect(cornerRadius: 20, style: .continuous))
		// The same text size for everyone, so a card always fits its frame.
		.dynamicTypeSize(.large)
	}

	/// Such as "September 2017". Only the year when the catalogue doesn't know the month, so nothing is made up.
	private var releaseLine: String? {
		let parts = (device.released ?? "").split(separator: "-").compactMap { Int($0) }
		guard let year = parts.first ?? device.year else { return nil }
		var calendar = Calendar(identifier: .gregorian)
		calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
		guard parts.count >= 2, let month = calendar.date(from: DateComponents(year: year, month: parts[1], day: 1)) else {
			return String(year)
		}
		let formatter = DateFormatter()
		formatter.locale = Locale(identifier: "en_AU")
		formatter.timeZone = TimeZone(identifier: "UTC")
		formatter.dateFormat = "LLLL yyyy"
		return formatter.string(from: month)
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
