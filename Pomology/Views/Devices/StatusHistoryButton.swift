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

/// Software support on the left, and every status the device has had on the right, each with the day it began.
struct StatusHistoryView: View {
	let device: Device
	@Environment(\.catalogue) private var catalogue

	/// Fixed, so the card never stretches to the window. It fits the narrowest iPhone.
	static let width: CGFloat = 348

	private static let dateStyle = Date.FormatStyle(date: .abbreviated, time: .omitted, timeZone: .gmt)

	var body: some View {
		let history = catalogue.statusHistory(of: device)
		let support = catalogue.softwareSupport(for: device)
		HStack(alignment: .top, spacing: 16) {
			if let support { supportColumn(support) }
			historyColumn(history)
		}
		.padding(20)
		.frame(width: Self.width, alignment: .leading)
	}

	private func supportColumn(_ support: SoftwareSupport) -> some View {
		VStack(alignment: .leading, spacing: 18) {
			Text("Software Support")
				.font(.headline)
			VStack(alignment: .leading, spacing: 4) {
				Text("Started on")
					.font(.footnote)
					.foregroundStyle(.secondary)
				Text(support.launch.label)
			}
			VStack(alignment: .leading, spacing: 4) {
				Text("Updates")
					.font(.footnote)
					.foregroundStyle(.secondary)
				Text(updatesText(support))
					.fixedSize(horizontal: false, vertical: true)
			}
		}
		.frame(width: 112, alignment: .leading)
	}

	private func historyColumn(_ history: [StatusChange]) -> some View {
		VStack(alignment: .leading, spacing: 18) {
			Text("Status")
				.font(.headline)
			ForEach(history) { change in
				VStack(alignment: .leading, spacing: 4) {
					StatusBadge(status: change.status)
						.liftSlot(change.status == catalogue.status(of: device))
					Text(dateText(change))
						.font(.footnote)
						.foregroundStyle(.secondary)
				}
			}
		}
	}

	/// Vintage and Obsolete days are worked out from when Apple stopped selling it, so they're marked as approximate.
	private func dateText(_ change: StatusChange) -> String {
		guard let since = change.since else { return "Date unknown" }
		let isEstimate = change.status == .vintage || change.status == .obsolete
		return "\(isEstimate ? "~" : "")\(since.formatted(Self.dateStyle))"
	}

	private func updatesText(_ support: SoftwareSupport) -> String {
		guard let updates = support.updates, let last = support.last else { return "Unknown" }
		let count = "\(support.isEstimate ? "~" : "")\(updates) \(updates == 1 ? "update" : "updates")"
		return "\(count), to \(last.label)"
	}
}
