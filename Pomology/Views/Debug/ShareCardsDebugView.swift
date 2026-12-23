#if DEBUG
	import Defaults
	import SwiftUI

	/// Every kind of share card, drawn the way they're shared. Each kind shows its first item and the one with the most text, which is the likeliest not to fit.
	struct ShareCardsDebugView: View {
		@Environment(\.catalogue) private var catalogue
		@Default(.units) private var units

		var body: some View {
			ScrollView {
				LazyVStack(alignment: .leading, spacing: 32) {
					ForEach(groups) { group in
						VStack(alignment: .leading, spacing: 12) {
							Text(group.title)
								.font(.title2.bold())
								.accessibilityAddTraits(.isHeader)
							LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 20)], spacing: 20) {
								ForEach(group.samples) { ShareCardSampleView(sample: $0) }
							}
						}
					}
				}
				.frame(maxWidth: 1200, alignment: .leading)
				.padding(20)
				.frame(maxWidth: .infinity)
			}
			.scrollEdgeEffectStyle(.soft, for: .all)
			.navigationTitle("Share Cards")
			.toolbarTitleView("Share Cards")
		}

		private var groups: [ShareCardSampleGroup] {
			[
				ShareCardSampleGroup(title: "Devices", samples: DeviceCategory.allCases.flatMap { category in
					picks(catalogue.devices(in: category), text: \.name).map { device in
						let finish = device.finishes.first
						return ShareCardSample(device.id, artwork: [ShareCardPhoto.artwork(for: device, finish: finish)]) {
							DeviceShareCard(device: device, finish: finish)
						}
					}
				}),
				ShareCardSampleGroup(title: "Compare", samples: comparisons),
				// Watch bands have no Share button.
				ShareCardSampleGroup(title: "Chips, Accessories and Legacy", samples: Part.Kind.allCases.filter { $0 != .band }.flatMap { kind in
					picks(catalogue.parts(kind), text: \.name).map { part in
						ShareCardSample(part.id, artwork: [PartShareCard.artwork(for: part)]) { PartShareCard(part: part) }
					}
				}),
				ShareCardSampleGroup(title: "Systems", samples: OperatingSystem.Platform.allCases.flatMap { platform in
					picks(catalogue.systems.filter { $0.platform == platform }, text: \.title).map { system in
						ShareCardSample(system.id, artwork: [SystemShareIcon.artwork(for: system)]) { SystemShareCard(system: system) }
					}
				}),
				ShareCardSampleGroup(title: "Leaders", samples: catalogue.leaders.map { leader in
					ShareCardSample(leader.id, artwork: [.asset(leader.portrait)]) { LeaderShareCard(leader: leader) }
				}),
				ShareCardSampleGroup(title: "Betas", samples: BetaTimeline.Platform.allCases.flatMap { platform in
					picks(catalogue.betaTimelines.filter { $0.platform == platform }, text: \.title).map { timeline in
						let system = catalogue.system(timeline.systemID)
						return ShareCardSample(timeline.id, artwork: [system.flatMap { SystemShareIcon.artwork(for: $0) }]) {
							BetaTimelineShareCard(timeline: timeline, system: system)
						}
					}
				}),
				ShareCardSampleGroup(title: "Past Events", samples: picks(catalogue.events, text: title(of:)).map { event in
					ShareCardSample(event.id, artwork: [ShareCardArtwork(asset: event.icon?.asset)]) {
						EventShareCard(event: event, title: title(of: event))
					}
				}),
				ShareCardSampleGroup(title: "Confirmed Events", samples: catalogue.confirmedEvents.map { event in
					ShareCardSample(event.id, artwork: [ShareCardArtwork(asset: event.icon?.asset)]) { ConfirmedEventShareCard(event: event) }
				}),
				ShareCardSampleGroup(title: "Upcoming Events", samples: catalogue.upcomingEvents.map { event in
					ShareCardSample(event.id) { UpcomingEventShareCard(event: event) }
				}),
				ShareCardSampleGroup(title: "Glossary", samples: glossaryPicks.map { term in
					ShareCardSample(term.id) { GlossaryShareCard(term: term) }
				}),
				ShareCardSampleGroup(title: "Utilities", samples: UtilityKind.allCases.map { kind in
					ShareCardSample(kind.rawValue) { UtilityShareCard(kind: kind) }
				}),
			].filter { !$0.samples.isEmpty }
		}

		/// Two and three devices, in light and dark.
		private var comparisons: [ShareCardSample] {
			let devices = Array(catalogue.devices.filter { $0.category == "iphone" }.prefix(3))
			return [2, 3].filter { $0 <= devices.count }.flatMap { count in
				let compared = Array(devices.prefix(count))
				return ShareCardStyle.allCases.map { style in
					ShareCardSample(
						"\(count) devices, \(style.rawValue)",
						artwork: compared.map { ShareCardPhoto.artwork(for: $0, finish: $0.finishes.first) }
					) {
						CompareShareCard(
							devices: compared,
							style: style,
							catalogue: catalogue,
							formatter: SpecFormatter(units: units, catalogue: catalogue)
						)
					}
				}
			}
		}

		/// The longest definition as well as the longest name.
		private var glossaryPicks: [GlossaryTerm] {
			let terms = catalogue.glossary.flatMap(\.terms)
			var result = picks(terms, text: \.term)
			for term in picks(terms, text: \.definition) where !result.contains(term) {
				result.append(term)
			}
			return result
		}

		private func title(of event: PastEvent) -> String {
			event.name?.value.string ?? event.title
		}

		/// The first item, and the one with the longest text when that's another.
		private func picks<Item: Identifiable>(_ items: [Item], text: (Item) -> String) -> [Item] {
			guard let first = items.first, let longest = items.max(by: { text($0).count < text($1).count }) else { return [] }
			return first.id == longest.id ? [first] : [first, longest]
		}
	}

	private struct ShareCardSampleGroup: Identifiable {
		let title: String
		let samples: [ShareCardSample]

		var id: String { title }
	}

	private struct ShareCardSample: Identifiable {
		let id: String
		let artwork: [ShareCardArtwork]
		let card: () -> AnyView

		init(_ id: String, artwork: [ShareCardArtwork?] = [], @ViewBuilder card: @escaping () -> some View) {
			self.id = id
			self.artwork = artwork.compactMap(\.self)
			self.card = { AnyView(card()) }
		}
	}

	/// One card as the picture that would be shared, so anything that doesn't draw in time shows up here too.
	private struct ShareCardSampleView: View {
		@State private var picture: CGImage?
		let sample: ShareCardSample

		var body: some View {
			VStack(spacing: 8) {
				Color.clear
					.aspectRatio(ShareCardLayout.size.width / ShareCardLayout.size.height, contentMode: .fit)
					.overlay {
						if let picture {
							Image(decorative: picture, scale: ShareCardLayout.scale)
								.resizable()
								.scaledToFit()
								.clipShape(.rect(cornerRadius: 16, style: .continuous))
								.shadow(color: .black.opacity(0.15), radius: 8, y: 3)
						} else {
							ProgressView()
						}
					}
				Text(sample.id)
					.font(.caption.monospaced())
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
			.task(id: sample.id) {
				draw()
				var arrived = false
				for artwork in sample.artwork {
					if await artwork.load() { arrived = true }
					if Task.isCancelled { return }
				}
				if arrived { draw() }
			}
		}

		private func draw() {
			picture = ShareCardRenderer.render(sample.card(), named: sample.id)?.preview
		}
	}
#endif
