import SwiftUI

/// A big button in a page: its title and a chevron, with a row of pictures underneath of what it opens.
struct ShowcaseCard<Pictures: View>: View {
	let title: String
	/// Replaces the chevron with a spinner.
	var isLoading = false
	let action: () -> Void
	@ViewBuilder let pictures: Pictures

	var body: some View {
		let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
		Button(action: action) {
			VStack(alignment: .leading, spacing: 14) {
				HStack {
					Text(title)
						.font(.title2.bold())
					Spacer()
					if isLoading {
						ProgressView().controlSize(.small)
					} else {
						Image(systemName: "chevron.right")
							.font(.headline)
							.foregroundStyle(.secondary)
					}
				}
				WholePictureRow { pictures }
					.accessibilityHidden(true)
					.allowsHitTesting(false)
			}
			.padding(16)
			.background(.primary.opacity(0.06), in: shape)
			.overlay { shape.strokeBorder(.primary.opacity(0.1), lineWidth: 2) }
			.contentShape(shape)
		}
		.buttonStyle(.plain)
		.disabled(isLoading)
		.accessibilityLabel(title)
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

/// Two columns of something to pick from, in a sheet with its own title and close button.
struct TwoColumnSheet<Cells: View>: View {
	@Environment(\.dismiss) private var dismiss
	let title: String
	@ViewBuilder let cells: Cells

	var body: some View {
		NavigationStack {
			ScrollView {
				LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14, alignment: .top), count: 2), spacing: 18) {
					cells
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
