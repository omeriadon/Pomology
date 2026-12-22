import ImageIO
import SwiftUI

/// A big button in a page: its title and a chevron, with a row of pictures underneath of what it opens.
struct ShowcaseCard<Pictures: View>: View {
	let title: String
	var subtitle: String?
	/// Replaces the chevron with a spinner.
	var isLoading = false
	let action: () -> Void
	@ViewBuilder let pictures: Pictures

	var body: some View {
		Button(action: action) {
			ShowcaseCardBody(title: title, subtitle: subtitle, isLoading: isLoading) {
				pictures
			}
		}
		.buttonStyle(.plain)
		.disabled(isLoading)
		.accessibilityLabel(subtitle.map { "\(title), \($0)" } ?? title)
	}
}

/// The visual chrome shared by showcase cards, whether wrapped in a `Button` or a `RouteLink`.
struct ShowcaseCardBody<Kicker: View, Pictures: View>: View {
	let title: String
	var subtitle: String?
	var isLoading = false
	var showsPictures = true
	@ViewBuilder let kicker: Kicker
	@ViewBuilder let pictures: Pictures

	init(
		title: String,
		subtitle: String? = nil,
		isLoading: Bool = false,
		showsPictures: Bool = true,
		@ViewBuilder kicker: () -> Kicker,
		@ViewBuilder pictures: () -> Pictures
	) {
		self.title = title
		self.subtitle = subtitle
		self.isLoading = isLoading
		self.showsPictures = showsPictures
		self.kicker = kicker()
		self.pictures = pictures()
	}

	var body: some View {
		let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
		VStack(alignment: .leading, spacing: 14) {
			HStack {
				VStack(alignment: .leading, spacing: 4) {
					kicker
					VStack(alignment: .leading, spacing: 2) {
						Text(title)
							.font(.title2.bold())
							.multilineTextAlignment(.leading)
							.fixedSize(horizontal: false, vertical: true)
						if let subtitle {
							Text(subtitle)
								.font(.subheadline)
								.foregroundStyle(.secondary)
								.multilineTextAlignment(.leading)
						}
					}
				}
				Spacer()
				if isLoading {
					ProgressView().controlSize(.small)
				} else {
					Image(systemName: "chevron.right")
						.font(.headline)
						.foregroundStyle(.secondary)
				}
			}
			if showsPictures {
				WholePictureRow { pictures }
					.accessibilityHidden(true)
					.allowsHitTesting(false)
			}
		}
		.padding(16)
		.background(.primary.opacity(0.06), in: shape)
		.overlay { shape.strokeBorder(.primary.opacity(0.1), lineWidth: 2) }
		.contentShape(shape)
	}
}

extension ShowcaseCardBody where Kicker == EmptyView {
	init(
		title: String,
		subtitle: String? = nil,
		isLoading: Bool = false,
		showsPictures: Bool = true,
		@ViewBuilder pictures: () -> Pictures
	) {
		self.init(
			title: title,
			subtitle: subtitle,
			isLoading: isLoading,
			showsPictures: showsPictures,
			kicker: { EmptyView() },
			pictures: pictures
		)
	}
}

/// A photo in a `ShowcaseCard`. It's framed to the photo's shape, read from the file's header,
/// so the row has its final height before the photo has loaded.
struct ShowcasePicture: View {
	/// More than could ever fit across the widest card, so there's no need to make or load the rest.
	static let limit = 24

	@Environment(\.colorScheme) private var colorScheme
	let asset: String

	var body: some View {
		if let ratio = Self.ratio(of: asset, dark: colorScheme == .dark) {
			CatalogueImage(asset)
				.aspectRatio(ratio, contentMode: .fit)
		} else {
			// Not on this device yet, so its shape isn't known.
			CatalogueImage(asset)
		}
	}

	private static func ratio(of asset: String, dark: Bool) -> CGFloat? {
		guard let url = CatalogueFiles.cachedImageURL(asset: asset, dark: dark, small: true),
		      let source = CGImageSourceCreateWithURL(url as CFURL, nil),
		      let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
		      let width = properties[kCGImagePropertyPixelWidth] as? Int,
		      let height = properties[kCGImagePropertyPixelHeight] as? Int,
		      width > 0, height > 0
		else { return nil }
		// Matches the decoder, which turns a photo upright only when it also scales it down.
		let isTurned = (properties[kCGImagePropertyOrientation] as? Int ?? 1) >= 5
			&& max(width, height) > (CatalogueImages.Quality.thumbnail.maxPixels ?? .max)
		return isTurned ? CGFloat(height) / CGFloat(width) : CGFloat(width) / CGFloat(height)
	}
}

/// Pictures in a row at one height, each at its own shape. They shrink a little to fit, and any that still don't
/// are left out, so none is ever cut off.
struct WholePictureRow: Layout {
	var maxHeight: CGFloat = 132
	var minHeight: CGFloat = 72
	var spacing: CGFloat = 10

	func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
		let (height, widths) = row(in: proposal.width ?? .infinity, subviews)
		let total = widths.reduce(0, +) + spacing * CGFloat(max(widths.count - 1, 0))
		return CGSize(width: proposal.width.map { $0.isFinite ? $0 : total } ?? total, height: height)
	}

	func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
		let (height, widths) = row(in: bounds.width, subviews)
		var x = bounds.minX
		for (index, subview) in subviews.enumerated() {
			guard index < widths.count else {
				subview.place(at: bounds.origin, proposal: .zero)
				continue
			}
			subview.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: widths[index], height: height))
			x += widths[index] + spacing
		}
	}

	/// The height everything is drawn at, and the width of each picture that fits.
	private func row(in width: CGFloat, _ subviews: Subviews) -> (height: CGFloat, widths: [CGFloat]) {
		let full = subviews.map { $0.sizeThatFits(ProposedViewSize(width: nil, height: maxHeight)).width }
		var count = full.count
		while count > 0 {
			let room = width - spacing * CGFloat(count - 1)
			let scale = min(1, room / max(full.prefix(count).reduce(0, +), 1))
			if count == 1 || maxHeight * scale >= minHeight {
				return (maxHeight * max(scale, 0), full.prefix(count).map { $0 * max(scale, 0) })
			}
			count -= 1
		}
		return (0, [])
	}
}
