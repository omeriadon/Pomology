import SwiftUI

/// Jumps between sections. Tap a symbol, or drag along the rail to scrub.
struct SectionRail: View {
	@State private var height: CGFloat = 0
	@State private var railTop: CGFloat = 0
	/// The device these sections belong to.
	let page: String
	let sections: [DeviceView.Section]
	let current: String?
	/// Where the device page's white header ends, in `DeviceView.pageSpace`.
	var whiteBottom: CGFloat = 0
	let jump: (String) -> Void

	private var currentID: String? { current ?? sections.first?.id }

	var body: some View {
		// Short windows scroll the rail, so there's no scrubbing to fight with.
		ViewThatFits(in: .vertical) {
			buttons
				.onGeometryChange(for: CGFloat.self, of: \.size.height) { height = $0 }
				// Takes over from the button once the finger moves, so lifting it doesn't jump back.
				.highPriorityGesture(scrub)
			ScrollViewReader { rail in
				ScrollView {
					buttons
				}
				.scrollIndicators(.never)
				.scrollEdgeEffectStyle(.soft, for: .all)
				.onChange(of: currentID) {
					if let currentID { rail.scrollTo(currentID) }
				}
			}
		}
		.frame(width: 44)
		.haptic(.selection, trigger: currentID, on: page)
	}

	private var buttons: some View {
		VStack(spacing: 0) {
			ForEach(Array(sections.enumerated()), id: \.element.id) { index, section in
				let midY = railTop + (CGFloat(index) + 0.5) * RailButton.height
				RailButton(
					section: section,
					isCurrent: section.id == currentID,
					isOnWhite: midY < whiteBottom,
					jump: jump
				)
				.equatable()
			}
		}
		.onGeometryChange(for: CGFloat.self) {
			$0.frame(in: .named(DeviceView.pageSpace)).minY
		} action: {
			railTop = $0
		}
	}

	private var scrub: some Gesture {
		DragGesture(minimumDistance: 8)
			.onChanged { drag in
				guard height > 0, !sections.isEmpty else { return }
				let index = Int(drag.location.y / height * CGFloat(sections.count))
				let id = sections[min(max(index, 0), sections.count - 1)].id
				if id != currentID { jump(id) }
			}
	}
}
