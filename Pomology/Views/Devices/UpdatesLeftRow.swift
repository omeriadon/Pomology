import SwiftUI

/// A device page's estimate of how many more major OS versions it will get, laid out like a spec row with what it's
/// judged from underneath, so it never reads as one of Apple's specs.
struct UpdatesLeftRow: View {
	let updates: UpdatesLeft

	var body: some View {
		VStack(alignment: .leading, spacing: 4) {
			HStack(alignment: .firstTextBaseline, spacing: 16) {
				Text("Updates Left").foregroundStyle(.secondary)
				Spacer(minLength: 0)
				Text(value).multilineTextAlignment(.trailing)
			}
			Text(explanation)
				.font(.caption)
				.foregroundStyle(.secondary)
				.fixedSize(horizontal: false, vertical: true)
		}
		.padding(.vertical, 9)
		.accessibilityElement(children: .ignore)
		.accessibilityLabel("Updates left, estimated: \(value)")
		.accessibilityHint(explanation)
	}

	private var value: String {
		switch updates {
			case .ended:
				"None"
			case let .estimate(estimate) where estimate.remaining == 0:
				"Could end soon"
			case let .estimate(estimate):
				"About \(estimate.remaining) more"
		}
	}

	private var explanation: String {
		switch updates {
			case let .ended(platform):
				return "It no longer gets new major versions of \(platform.rawValue)."
			case let .estimate(estimate):
				let usual = "\(estimate.typical) major \(estimate.platform.rawValue) \(estimate.typical == 1 ? "update" : "updates")"
				if estimate.remaining == 0 {
					return "An estimate: it has had as many as \(estimate.basis) usually get, \(usual) after the version they shipped with, so the next release could leave it out."
				}
				return "An estimate: \(estimate.basis) usually get \(usual) after the version they shipped with, and this one has had \(estimate.received)."
		}
	}
}
