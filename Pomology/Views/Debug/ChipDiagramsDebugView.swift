#if DEBUG
	import SwiftUI

	/// Every chip badge and icon, then the boxes for one chip of each distinct die layout, so they can be iterated on together.
	struct ChipDiagramsDebugView: View {
		@Environment(\.catalogue) private var catalogue

		private static let samples: [(group: String, id: String)] = [
			("No Neural Engine", "a10-fusion"),
			("A Series", "a18-pro"),
			("A Series, Dual Neural Engine", "a20-pro"),
			("M Series, Graphite", "m1"),
			("M Series, Five Versions", "m4"),
			("Three Kinds of Core", "m6"),
			("Pro", "m4-pro"),
			("Max", "m3-max"),
			("Two Dies", "m5-pro"),
			("Two Dies, Bigger GPU", "m5-max"),
			("Two Max Dies", "m1-ultra"),
			("Four Dies", "m5-ultra"),
			("CPU and GPU Only", "a5x"),
			("Versions, No Diagram", "a5"),
		]

		var body: some View {
			ScrollView {
				VStack(alignment: .leading, spacing: 24) {
					ForEach(Part.Kind.chipKinds) { kind in
						icons(kind)
					}
					ForEach(Self.samples, id: \.id) { sample in
						if let part = catalogue.parts[sample.id] {
							VStack(alignment: .leading, spacing: 8) {
								HStack(alignment: .firstTextBaseline) {
									Text(sample.group)
										.font(.headline)
									Spacer()
									RouteLink(route: .part(part.id)) {
										Text(part.name)
											.font(.caption)
											.foregroundStyle(.secondary)
									}
									.buttonStyle(.plain)
								}
								ChipConfigurationsSection(part: part)
							}
						}
					}
				}
				.frame(maxWidth: 680)
				.padding(20)
				.frame(maxWidth: .infinity)
			}
			.navigationTitle("Chip Diagrams")
		}

		private func icons(_ kind: Part.Kind) -> some View {
			VStack(alignment: .leading, spacing: 8) {
				Text(kind.title)
					.font(.headline)
				LazyVGrid(columns: [GridItem(.adaptive(minimum: 32), spacing: 10)], spacing: 10) {
					ForEach(catalogue.parts(kind)) { part in
						ChipBadge(name: part.name)
					}
				}
				LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 14)], spacing: 14) {
					ForEach(catalogue.parts(kind)) { part in
						RouteLink(route: .part(part.id)) {
							ChipArtwork(name: part.name, fitting: 84)
								.frame(width: 84, height: 84)
						}
						.buttonStyle(.plain)
						.accessibilityLabel(part.name)
					}
				}
			}
		}
	}
#endif
