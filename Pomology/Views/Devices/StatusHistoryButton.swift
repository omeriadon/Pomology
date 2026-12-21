import SwiftUI

/// The status tag on a device page. Tapping it shows every status the device has had, and when, beside its software support.
/// On iPhone and iPad the tag lifts into that history with Portal. The Mac shows it in a popover.
struct StatusHistoryButton: View {
	let device: Device
	@Environment(\.catalogue) private var catalogue
	@State private var isShowing = false

	var body: some View {
		#if canImport(UIKit)
			LiftCard {
				StatusBadge(status: catalogue.status(of: device))
			} card: {
				StatusHistoryView(device: device)
			}
		#else
			tag
				.popover(isPresented: $isShowing, arrowEdge: .bottom) {
					StatusHistoryView(device: device)
				}
		#endif
	}

	private var tag: some View {
		Button {
			isShowing = true
		} label: {
			StatusBadge(status: catalogue.status(of: device))
		}
		.buttonStyle(.plain)
		.contentShape(.capsule)
	}
}
