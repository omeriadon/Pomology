import SwiftUI

/// Jumps between sections. Tap a symbol, or drag along the rail to scrub.
struct SectionRail: View {
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@State private var height: CGFloat = 0
	let sections: [DeviceView.Section]
	@Binding var current: String?
	let showsTitles: Bool

	private var currentID: String? { current ?? sections.first?.id }

	var body: some View {
		VStack(alignment: .leading, spacing: 0) {
			ForEach(sections) { section in
				let isCurrent = section.id == currentID
				Button {
					jump(to: section)
				} label: {
					HStack(spacing: 10) {
						Image(systemName: section.symbol)
							.frame(width: 22)
						if showsTitles { Text(section.title).lineLimit(1) }
					}
					.font(showsTitles ? .subheadline : .footnote)
					.fontWeight(isCurrent ? .semibold : .regular)
					.foregroundStyle(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
					.frame(minWidth: 44, minHeight: 34, alignment: showsTitles ? .leading : .center)
					.contentShape(.rect)
				}
				.buttonStyle(.plain)
				.accessibilityLabel(section.title)
				.accessibilityAddTraits(isCurrent ? .isSelected : [])
			}
		}
		.frame(width: showsTitles ? 190 : 44, alignment: .leading)
		.onGeometryChange(for: CGFloat.self, of: \.size.height) { height = $0 }
		.simultaneousGesture(
			DragGesture(minimumDistance: 8)
				.onChanged { drag in
					guard height > 0, !sections.isEmpty else { return }
					let index = Int(drag.location.y / height * CGFloat(sections.count))
					jump(to: sections[min(max(index, 0), sections.count - 1)])
				}
		)
		.haptic(.selection, trigger: currentID)
	}

	private func jump(to section: DeviceView.Section) {
		guard section.id != current else { return }
		withAnimation(reduceMotion ? nil : .snappy) { current = section.id }
	}
}
