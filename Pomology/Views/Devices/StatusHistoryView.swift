import SwiftUI

/// Software support on the left, and every status the device has had on the right, each with the day it began.
struct StatusHistoryView: View {
	let device: Device
	@Environment(\.catalogue) private var catalogue
	@Environment(\.windowWidth) private var windowWidth

	private static let dateStyle = Date.FormatStyle(date: .abbreviated, time: .omitted, timeZone: .gmt)

	/// Keeps the card inside the window with breathing room on both sides.
	private var maxWidth: CGFloat? {
		windowWidth.map { max(0, $0 - 32) }
	}

	var body: some View {
		let history = catalogue.statusHistory(of: device)
		let support = catalogue.softwareSupport(for: device)
		CappedWidth(maxWidth: maxWidth) {
			HStack(alignment: .top, spacing: 16) {
				if let support { supportColumn(support) }
				// Its pills are the wider ones, so it takes what it needs first.
				historyColumn(history)
					.layoutPriority(1)
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 20)
		}
	}

	private func supportColumn(_ support: SoftwareSupport) -> some View {
		VStack(alignment: .leading, spacing: 18) {
			Text("Software\nSupport")
				.font(.headline)
			supportRow(support.launch.label, symbol: "shippingbox", tint: .blue, caption: "Started on")
			supportRow(yearsText(support), symbol: "calendar", tint: yearsTint(support), caption: updatesText(support))
			if let last = support.last {
				supportRow(
					last.label,
					symbol: "flag.checkered",
					tint: .indigo,
					caption: support.isEstimate ? "Latest expected" : "Last version"
				)
			}
		}
	}

	private func supportRow(_ title: String, symbol: String, tint: Color, caption: String) -> some View {
		VStack(alignment: .leading, spacing: 4) {
			TintedPill(title: title, symbol: symbol, tint: tint)
			Text(caption)
				.font(.footnote)
				.foregroundStyle(.secondary)
		}
		.accessibilityElement(children: .ignore)
		.accessibilityLabel(caption)
		.accessibilityValue(title)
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

	/// Apple releases one major version a year, so the versions still to come are also the years left.
	private func yearsText(_ support: SoftwareSupport) -> String {
		guard let remaining = support.remaining else { return "Unknown" }
		guard support.isEstimate else { return "Ended" }
		guard remaining > 0 else { return "<1 year left" }
		return "~\(remaining) \(remaining == 1 ? "year" : "years") left"
	}

	private func yearsTint(_ support: SoftwareSupport) -> Color {
		guard let remaining = support.remaining else { return .secondary }
		return switch remaining {
			case ...0: .red
			case 1 ... 2: .orange
			default: .green
		}
	}

	private func updatesText(_ support: SoftwareSupport) -> String {
		guard let updates = support.updates else { return "Updates" }
		return "\(support.isEstimate ? "~" : "")\(updates) \(updates == 1 ? "update" : "updates") total"
	}
}

/// Caps the width proposed to its child without stretching to fill that width when the child needs less.
private struct CappedWidth: Layout {
	let maxWidth: CGFloat?

	func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
		guard let subview = subviews.first else { return .zero }
		let width: CGFloat? = switch (proposal.width, maxWidth) {
			case let (proposed?, limit?): min(proposed, limit)
			case let (proposed?, nil): proposed
			case let (nil, limit?): limit
			case (nil, nil): nil
		}
		return subview.sizeThatFits(ProposedViewSize(width: width, height: proposal.height))
	}

	func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
		guard let subview = subviews.first else { return }
		subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
	}
}
