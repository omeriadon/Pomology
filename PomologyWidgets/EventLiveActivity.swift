#if os(iOS)
	import ActivityKit
	import SwiftUI
	import WidgetKit

	struct EventLiveActivity: Widget {
		var body: some WidgetConfiguration {
			ActivityConfiguration(for: EventActivityAttributes.self) { context in
				LockScreenEventActivityView(context: context)
					.activityBackgroundTint(.black.opacity(0.85))
					.activitySystemActionForegroundColor(.white)
					.widgetURL(URL(string: "pomology://event/\(context.attributes.eventID)"))
			} dynamicIsland: { context in
				DynamicIsland {
					DynamicIslandExpandedRegion(.leading) {
						PhaseBadge(phase: context.state.phase)
							.padding(.leading, 4)
					}
					DynamicIslandExpandedRegion(.trailing) {
						timerView(for: context)
							.font(.caption.weight(.semibold).monospacedDigit())
							.foregroundStyle(context.state.phase == .live ? .red : .secondary)
							.padding(.trailing, 4)
					}
					DynamicIslandExpandedRegion(.center) {
						VStack(spacing: 2) {
							if let name = context.attributes.eventName {
								Text(name.uppercased())
									.font(.caption2.weight(.semibold))
									.foregroundStyle(.secondary)
									.lineLimit(1)
							}
							Text(context.attributes.title)
								.font(.headline)
								.lineLimit(1)
						}
					}
					DynamicIslandExpandedRegion(.bottom) {
						HStack(spacing: 8) {
							Text(context.state.headline ?? context.state.status)
								.font(.subheadline)
								.foregroundStyle(.secondary)
								.lineLimit(2)
							Spacer(minLength: 0)
							if context.state.announcementCount > 0 {
								Label("\(context.state.announcementCount)", systemImage: "sparkles")
									.font(.caption.weight(.semibold))
									.padding(.horizontal, 8)
									.padding(.vertical, 4)
									.background(.white.opacity(0.14), in: .capsule)
							}
						}
						.padding(.horizontal, 4)
					}
				} compactLeading: {
					if context.state.phase == .live {
						Circle()
							.fill(.red)
							.frame(width: 8, height: 8)
							.padding(.leading, 4)
					} else {
						Image(systemName: "applelogo")
							.font(.caption)
							.foregroundStyle(.tint)
					}
				} compactTrailing: {
					switch context.state.phase {
						case .live:
							Text("LIVE")
								.font(.caption2.weight(.bold))
								.foregroundStyle(.red)
						case .upcoming:
							Text(context.attributes.startsAt, style: .timer)
								.font(.caption2.weight(.semibold).monospacedDigit())
								.frame(maxWidth: 44)
						case .ended:
							Image(systemName: "checkmark.circle.fill")
								.font(.caption)
								.foregroundStyle(.secondary)
					}
				} minimal: {
					if context.state.phase == .live {
						Circle()
							.fill(.red)
							.frame(width: 8, height: 8)
					} else {
						Image(systemName: "applelogo")
							.font(.caption2)
							.foregroundStyle(.tint)
					}
				}
				.widgetURL(URL(string: "pomology://event/\(context.attributes.eventID)"))
			}
		}

		@ViewBuilder
		private func timerView(for context: ActivityViewContext<EventActivityAttributes>) -> some View {
			switch context.state.phase {
				case .upcoming:
					Text(context.attributes.startsAt, style: .timer)
				case .live:
					Text(context.attributes.startsAt, style: .timer)
				case .ended:
					Text("Ended")
			}
		}
	}

	private struct LockScreenEventActivityView: View {
		let context: ActivityViewContext<EventActivityAttributes>

		var body: some View {
			VStack(alignment: .leading, spacing: 10) {
				HStack(spacing: 8) {
					PhaseBadge(phase: context.state.phase)
					if let name = context.attributes.eventName {
						Text(name)
							.font(.caption.weight(.semibold))
							.foregroundStyle(.white.opacity(0.75))
							.lineLimit(1)
					}
					Spacer(minLength: 0)
					switch context.state.phase {
						case .upcoming:
							HStack(spacing: 4) {
								Text("Starts in")
									.foregroundStyle(.white.opacity(0.7))
								Text(context.attributes.startsAt, style: .timer)
									.monospacedDigit()
							}
							.font(.caption.weight(.semibold))
							.foregroundStyle(.white)
						case .live:
							Text(context.attributes.startsAt, style: .timer)
								.font(.caption.weight(.semibold).monospacedDigit())
								.foregroundStyle(.red)
						case .ended:
							Text("Concluded")
								.font(.caption.weight(.medium))
								.foregroundStyle(.white.opacity(0.7))
					}
				}

				VStack(alignment: .leading, spacing: 3) {
					Text(context.attributes.title)
						.font(.headline.bold())
						.foregroundStyle(.white)
						.lineLimit(1)
					Text(context.state.headline ?? context.state.status)
						.font(.subheadline)
						.foregroundStyle(.white.opacity(0.8))
						.lineLimit(2)
				}

				if context.state.announcementCount > 0 {
					HStack {
						Label(
							context.state.announcementCount == 1 ? "1 announcement" : "\(context.state.announcementCount) announcements",
							systemImage: "sparkles"
						)
						.font(.caption.weight(.medium))
						.foregroundStyle(.white.opacity(0.85))
						Spacer(minLength: 0)
						Text("Open Pomology")
							.font(.caption2.weight(.semibold))
							.foregroundStyle(.white.opacity(0.6))
					}
				}
			}
			.padding(16)
		}
	}

	private struct PhaseBadge: View {
		let phase: EventActivityAttributes.Phase

		var body: some View {
			switch phase {
				case .live:
					HStack(spacing: 4) {
						Circle().fill(.white).frame(width: 6, height: 6)
						Text("LIVE")
							.font(.caption2.weight(.bold))
					}
					.foregroundStyle(.white)
					.padding(.horizontal, 8)
					.padding(.vertical, 3)
					.background(.red, in: .capsule)
				case .upcoming:
					Label("EVENT", systemImage: "calendar.badge.checkmark")
						.font(.caption2.weight(.bold))
						.foregroundStyle(.white)
						.padding(.horizontal, 8)
						.padding(.vertical, 3)
						.background(.white.opacity(0.18), in: .capsule)
				case .ended:
					Text("ENDED")
						.font(.caption2.weight(.bold))
						.foregroundStyle(.white.opacity(0.8))
						.padding(.horizontal, 8)
						.padding(.vertical, 3)
						.background(.white.opacity(0.14), in: .capsule)
			}
		}
	}

	#Preview("Live Activity - Live", as: .content, using: EventActivityAttributes(
		eventID: "confirmed-2027-09-10",
		title: "September Event",
		eventName: "Glowtime",
		format: .keynote,
		startsAt: .now.addingTimeInterval(-1200),
		watchURL: URL(string: "https://tv.apple.com/")
	)) {
		EventLiveActivity()
	} contentStates: {
		EventActivityAttributes.ContentState(
			phase: .live,
			status: "Tim Cook on stage",
			headline: "iPhone 19 Pro announced with A21 Pro",
			announcementCount: 3,
			endsAt: .now.addingTimeInterval(4800)
		)
	}
#endif
