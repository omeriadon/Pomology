import SwiftUI

/// Every Environment built into visionOS. Open a landscape to look around it.
struct EnvironmentsView: View {
	@Environment(\.catalogue) private var catalogue
	@State private var selected: VisionEnvironment?

	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 0) {
				ForEach(VisionEnvironment.Kind.allCases) { kind in
					let matching = catalogue.environments.filter { $0.kind == kind }
					if !matching.isEmpty {
						Text(kind.title)
							.font(.title2.bold())
							.accessibilityAddTraits(.isHeader)
							.padding(.top, kind == .landscape ? 4 : 32)
						LazyVGrid(columns: columns(for: kind), alignment: .leading, spacing: 20) {
							ForEach(matching) { environment in
								switch kind {
									case .landscape:
										LandscapeCard(environment: environment) { selected = environment }
									case .light:
										LightCell(environment: environment)
								}
							}
						}
						.padding(.top, 12)
					}
				}
			}
			.padding(.horizontal, 20)
			.padding(.vertical, 16)
		}
		.overlay {
			if catalogue.environments.isEmpty {
				ContentUnavailableView("No Environments Yet", systemImage: AppTab.environmentsSymbol)
			}
		}
		.requiresCatalogue(["environments"], title: String(localized: "Environments"))
		.toolbarTitleView(String(localized: "Environments"))
		.environmentViewer($selected)
	}

	private func columns(for kind: VisionEnvironment.Kind) -> [GridItem] {
		switch kind {
			case .landscape: [GridItem(.adaptive(minimum: 260, maximum: 460), spacing: 16, alignment: .top)]
			case .light: [GridItem(.adaptive(minimum: 96, maximum: 140), spacing: 16, alignment: .top)]
		}
	}
}

private struct LandscapeCard: View {
	@Environment(\.catalogue) private var catalogue
	let environment: VisionEnvironment
	let action: () -> Void

	var body: some View {
		let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
		Button(action: action) {
			VStack(alignment: .leading, spacing: 8) {
				Color.clear
					.aspectRatio(1.6, contentMode: .fit)
					.overlay { CatalogueImage(environment.preview, quality: .large, contentMode: .fill) }
					.clipShape(shape)
					.overlay { shape.strokeBorder(.primary.opacity(0.1), lineWidth: 1) }
					.overlay(alignment: .topTrailing) {
						if environment.isExplorable {
							Label("360°", systemImage: "view.3d")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.white)
								.padding(.horizontal, 10)
								.padding(.vertical, 6)
								.background(.ultraThinMaterial, in: .capsule)
								.environment(\.colorScheme, .dark)
								.padding(10)
						}
					}
				VStack(alignment: .leading, spacing: 2) {
					Text(environment.name)
						.font(.headline)
					Text([environment.place, catalogue.system(environment.system)?.title].compactMap(\.self).joined(separator: " · "))
						.font(.subheadline)
						.foregroundStyle(.secondary)
				}
				.lineLimit(1)
			}
			.contentShape(.rect)
		}
		.buttonStyle(.plain)
		.accessibilityElement(children: .combine)
		.accessibilityHint(environment.isExplorable ? "Opens a panorama to look around" : "Opens the picture")
	}
}

/// A light only tints the room, so there's nothing to open.
private struct LightCell: View {
	let environment: VisionEnvironment

	var body: some View {
		VStack(spacing: 8) {
			CatalogueImage(environment.preview, contentMode: .fill)
				.aspectRatio(1, contentMode: .fit)
				.clipShape(.circle)
				.frame(maxWidth: 96)
			Text(environment.name)
				.font(.subheadline.weight(.medium))
				.multilineTextAlignment(.center)
		}
		.frame(maxWidth: .infinity)
		.accessibilityElement(children: .combine)
	}
}
