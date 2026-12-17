import Defaults
import SwiftUI

/// The page for an event that has happened.
struct EventView: View {
	@Environment(\.catalogue) private var catalogue
	@Default(.combineVariants) private var combineVariants
	let event: PastEvent

	var body: some View {
		let devices = catalogue.devices(at: event)
		let systems = catalogue.systems(at: event)
		let entries = DeviceEntry.rows(for: devices, combine: combineVariants, currentDeviceID: catalogue.currentDevice?.id)
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 30) {
				header(devices: devices.withoutRepeatedVariants, systems: systems)

				if let invite = event.invite {
					EventSection {
						InviteArt(invite: invite)
							.clipShape(.rect(cornerRadius: 20, style: .continuous))
					}
				}

				EventSection {
					VStack(alignment: .leading, spacing: 14) {
						Text(event.summary)
							.font(.title3)
							.fontDesign(.serif)
							.lineSpacing(3)
							.textSelection(.enabled)
						VStack(spacing: 0) {
							if let name = event.name, let value = name.value.string {
								fact("Apple's Name", value, source: source(name.evidence))
								Divider()
							}
							fact("Date", eventDayTitle(event.day), source: source(event.date.evidence))
							Divider()
							fact("Format", event.format.title, source: nil)
						}
					}
				}

				if !entries.isEmpty {
					EventSection(title: "Devices") {
						VStack(alignment: .leading, spacing: 0) {
							ForEach(entries) { entry in
								DeviceListRow(entry: entry)
								if entry.id != entries.last?.id { Divider() }
							}
						}
					}
				}

				if !systems.isEmpty {
					EventSection(title: "Systems") {
						VStack(alignment: .leading, spacing: 0) {
							ForEach(systems) { system in
								RouteLink(route: .system(system.id)) {
									CatalogueRow(title: system.title) { side in
										SystemIcon(system: system, size: side)
									}
								}
								if system != systems.last { Divider() }
							}
						}
					}
				}

				if !event.highlights.isEmpty {
					EventSection(title: "Highlights") {
						VStack(alignment: .leading, spacing: 18) {
							ForEach(event.highlights, id: \.self) { highlight in
								EventHighlight(symbol: highlight.symbol, title: highlight.title, detail: highlight.description)
									.contextMenu { SourceLink(source: source(highlight.evidence)) }
							}
						}
					}
				}

				EventSection(title: "Sources") {
					VStack(alignment: .leading, spacing: 12) {
						ForEach(event.sources.sorted { $0.key < $1.key }, id: \.key) { item in
							Link(destination: item.value.url) {
								VStack(alignment: .leading, spacing: 2) {
									Text(item.value.title)
										.multilineTextAlignment(.leading)
									Text(item.value.publisher)
										.font(.caption)
										.foregroundStyle(.secondary)
								}
							}
						}
					}
				}
			}
			.padding(.bottom, 20)
		}
		.detailHeaderScroll(isWhite: !devices.isEmpty)
		.returnsToTop(for: event.id)
	}

	/// The photos on white, or the system icons, or the events symbol.
	private func header(devices: [Device], systems: [OperatingSystem]) -> some View {
		DetailHeader(isWhite: !devices.isEmpty, title: event.title) {
			if !devices.isEmpty {
				let shown = Array(devices.prefix(6))
				let perRow = shown.count > 3 ? (shown.count + 1) / 2 : max(shown.count, 1)
				VStack(spacing: 14) {
					ForEach(Array(stride(from: 0, to: shown.count, by: perRow)), id: \.self) { start in
						HStack(spacing: 14) {
							ForEach(shown[start ..< min(start + perRow, shown.count)]) { device in
								DeviceArt(device: device)
							}
						}
					}
				}
			} else if !systems.isEmpty {
				HStack(spacing: 14) {
					ForEach(systems.prefix(3)) { system in
						SystemIcon(system: system, size: systems.count == 1 ? 200 : 96)
					}
				}
			} else {
				Image(AppTab.eventsSymbol)
					.font(.system(size: 130))
					.foregroundStyle(.tint)
					.accessibilityHidden(true)
			}
		} subtitle: {
			VStack(spacing: 6) {
				EventKicker(format: event.format, name: event.name?.value.string)
				Text(eventDayTitle(event.day))
					.foregroundStyle(.secondary)
			}
		}
	}

	private func source(_ evidence: [Evidence]?) -> Source? {
		evidence?.first.flatMap { event.sources[$0.source] }
	}

	private func fact(_ label: String, _ value: String, source: Source?) -> some View {
		HStack(alignment: .firstTextBaseline, spacing: 16) {
			Text(label).foregroundStyle(.secondary)
			Spacer(minLength: 0)
			Text(value).multilineTextAlignment(.trailing)
		}
		.padding(.vertical, 9)
		.contentShape(.rect)
		.accessibilityElement(children: .combine)
		.contextMenu { SourceLink(source: source) }
	}
}

/// The page for a predicted event. It's marked as a guess throughout, and only gives the month, quarter, half or year.
struct UpcomingEventView: View {
	@Environment(\.catalogue) private var catalogue
	let event: UpcomingEvent

	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 30) {
				header

				if let summary = event.summary {
					EventSection {
						Text(summary)
							.font(.title3)
							.fontDesign(.serif)
							.lineSpacing(3)
					}
				}

				if let products = event.products, !products.isEmpty {
					EventSection(title: "Expected Products") {
						VStack(spacing: 14) {
							ForEach(products, id: \.self) { product in
								card(for: product)
							}
						}
					}
				}

				if let highlights = event.highlights, !highlights.isEmpty {
					EventSection(title: "Expected Highlights") {
						VStack(alignment: .leading, spacing: 18) {
							ForEach(highlights, id: \.self) { highlight in
								EventHighlight(symbol: highlight.symbol ?? "sparkles", title: highlight.title, detail: highlight.description)
							}
						}
					}
				}
			}
			.padding(.bottom, 20)
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
		.toolbarTitleDisplayMode(.inline)
		.returnsToTop(for: event.id)
	}

	private var header: some View {
		let expected = event.expected
		let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
		return EventSection {
			VStack(spacing: 14) {
				EventKicker(format: event.format, isPredicted: true)
				if let expected {
					Text(expected.title)
						.font(.system(.largeTitle, design: .serif, weight: .light))
						.foregroundStyle(.secondary)
				}
				Text(event.title)
					.font(.largeTitle.bold())
					.fontDesign(.serif)
					.accessibilityAddTraits(.isHeader)
				Label("A prediction. Apple hasn't announced this.", systemImage: "questionmark.circle")
					.font(.footnote)
					.foregroundStyle(.secondary)
			}
			.multilineTextAlignment(.center)
			.padding(28)
			.frame(maxWidth: .infinity)
			.background(Color.appAccent.opacity(0.07), in: shape)
			.overlay {
				shape.strokeBorder(Color.appAccent.opacity(0.7), style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
			}
			.padding(.top, 12)
		}
	}

	private func card(for product: UpcomingEvent.Product) -> some View {
		let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
		let category = DeviceCategory(rawValue: product.category)
		return VStack(alignment: .leading, spacing: 10) {
			Label {
				Text(product.name).font(.headline)
			} icon: {
				Image(systemName: category?.symbol ?? "questionmark").foregroundStyle(.tint)
			}
			if let note = product.note {
				Text(note)
					.font(.subheadline)
					.foregroundStyle(.secondary)
			}
			if let device = product.replaces.flatMap(catalogue.device) {
				Divider()
				Text("Would replace")
					.font(.caption)
					.foregroundStyle(.secondary)
				RouteLink(route: .device(device.id)) {
					CatalogueRow(title: device.name) { _ in
						DeviceArt(device: device)
					}
				}
			}
		}
		.padding(16)
		.frame(maxWidth: .infinity, alignment: .leading)
		.overlay {
			shape.strokeBorder(.tertiary, style: StrokeStyle(lineWidth: 1, dash: [6, 5]))
		}
	}
}

/// A titled block of an event's page, in the same column as other pages.
private struct EventSection<Content: View>: View {
	var title: String?
	@ViewBuilder var content: Content

	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			if let title {
				Text(title)
					.font(.title2.bold())
					.accessibilityAddTraits(.isHeader)
			}
			content
		}
		.frame(maxWidth: 680, alignment: .leading)
		.padding(.horizontal, 20)
		.frame(maxWidth: .infinity)
	}
}

private struct EventHighlight: View {
	let symbol: String
	let title: String
	let detail: String?

	var body: some View {
		HStack(alignment: .top, spacing: 14) {
			Image(systemName: symbol)
				.font(.title2)
				.foregroundStyle(.tint)
				.frame(width: 36)
				.accessibilityHidden(true)
			VStack(alignment: .leading, spacing: 3) {
				Text(title).font(.headline)
				if let detail {
					Text(detail).foregroundStyle(.secondary)
				}
			}
			Spacer(minLength: 0)
		}
		.contentShape(.rect)
		.accessibilityElement(children: .combine)
	}
}

private struct SourceLink: View {
	let source: Source?

	var body: some View {
		if let source {
			Link(destination: source.url) { Label("Open Source", systemImage: "safari") }
		}
	}
}

#Preview("Sample prediction") {
	NavigationStack {
		UpcomingEventView(event: UpcomingEvent.samples[1])
	}
	.environment(Browser())
}
