#if DEBUG
	import SwiftUI

	/// Every kind of share card, drawn the way they're shared. Each kind shows its first item and the one with the most text, which is the likeliest not to fit.
	struct ShareCardsDebugView: View {
		@Environment(\.catalogue) private var catalogue
		@State private var expanded: Set<String> = []

		var body: some View {
			ScrollView {
				LazyVStack(alignment: .leading, spacing: 20) {
					ForEach(groups) { group in
						DisclosureGroup(isExpanded: isExpanded(group)) {
							LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 20)], spacing: 20) {
								ForEach(group.samples) { ShareCardSampleView(sample: $0) }
							}
							.padding(.vertical, 12)
						} label: {
							Text(group.title)
								.font(.title2.bold())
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

		private func isExpanded(_ group: ShareCardSampleGroup) -> Binding<Bool> {
			Binding { expanded.contains(group.id) } set: { isExpanded in
				if isExpanded { expanded.insert(group.id) } else { expanded.remove(group.id) }
			}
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
				// Watch bands have no Share button.
				ShareCardSampleGroup(title: "Chips, Accessories and Legacy", samples: Part.Kind.allCases.filter { $0 != .band }.flatMap { kind in
					picks(catalogue.parts(kind), text: \.name).map { part in
						ShareCardSample(part.id, artwork: [PartShareCard.artwork(for: part)]) { PartShareCard(part: part) }
					}
				}),
				// Every one, as each has its own wallpaper.
				ShareCardSampleGroup(title: "Systems", samples: catalogue.systems.map { system in
					let wallpaper = catalogue.wallpapers(for: system).first
					return ShareCardSample(system.id, artwork: [SystemShareIcon.artwork(for: system), SystemShareCard.backdrop(wallpaper)]) {
						SystemShareCard(system: system, wallpaper: wallpaper)
					}
				}),
				ShareCardSampleGroup(title: "Leaders", samples: catalogue.leaders.map { leader in
					ShareCardSample(leader.id, artwork: [.asset(leader.portrait)]) { LeaderShareCard(leader: leader) }
				}),
				ShareCardSampleGroup(title: "Betas", samples: BetaTimeline.Platform.allCases.flatMap { platform in
					picks(catalogue.betaTimelines.filter { $0.platform == platform }, text: { $0.title + BetaTimelineShareCard.changes(in: $0) }).map { timeline in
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
				// Every one, as their icons and plans differ.
				ShareCardSampleGroup(title: "Services", samples: (catalogue.services.isEmpty ? [] : [
					ShareCardSample("services") { ServicesShareCard(services: catalogue.services) },
				]) + catalogue.services.map { service in
					ShareCardSample(service.id, artwork: [ShareCardArtwork(asset: service.icon)]) {
						ServiceShareCard(service: service, region: .current)
					}
				}),
				ShareCardSampleGroup(title: "Utilities", samples: UtilityKind.allCases.map { kind in
					ShareCardSample(kind.rawValue) { UtilityShareCard(kind: kind) }
				}),
			].filter { !$0.samples.isEmpty }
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
