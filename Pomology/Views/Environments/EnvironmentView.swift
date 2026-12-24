import SwiftUI

/// One Environment: its picture, where it is, the visionOS version it came with, and what it's like.
struct EnvironmentView: View {
	@Environment(\.catalogue) private var catalogue
	let environment: VisionEnvironment

	var body: some View {
		ScrollView {
			VStack(spacing: 24) {
				picture
				VStack(spacing: 6) {
					Text(environment.name)
						.font(.largeTitle.bold())
						.accessibilityAddTraits(.isHeader)
					if let place = environment.place {
						Text(place)
							.font(.subheadline)
							.foregroundStyle(.secondary)
					}
				}
				.multilineTextAlignment(.center)
				details
					.frame(maxWidth: 680, alignment: .leading)
			}
			.padding(.horizontal, 20)
			.padding(.top, 12)
			.padding(.bottom, 24)
			.frame(maxWidth: .infinity)
			.fontDesign(.monospaced)
		}
		.scrollEdgeEffectStyle(.soft, for: .all)
		.toolbarTitleDisplayMode(.inline)
		.returnsToTop(for: environment.id)
		.shareCardToolbar(.environment(environment.id), title: environment.name, artwork: ShareCardArtwork(asset: environment.preview)) {
			EnvironmentShareCard(environment: environment, system: catalogue.system(environment.system)?.title)
		}
	}

	private var picture: some View {
		let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
		return Color.clear
			.aspectRatio(VisionEnvironment.pictureShape, contentMode: .fit)
			.overlay { CatalogueImage(environment.preview, quality: .original) }
			.clipShape(shape)
			.overlay { shape.strokeBorder(.primary.opacity(0.1), lineWidth: 1) }
			.frame(maxWidth: 680)
			.accessibilityHidden(true)
	}

	private var details: some View {
		VStack(alignment: .leading, spacing: 16) {
			Text(environment.summary)
				.lineSpacing(4)
				.textSelection(.enabled)
			if let system = catalogue.system(environment.system) {
				RouteLink(route: .system(system.id)) {
					HStack {
						VStack(alignment: .leading, spacing: 2) {
							Text("Introduced").font(.caption).foregroundStyle(.secondary)
							Text(system.title)
						}
						Spacer()
						Image(systemName: "chevron.right")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.secondary)
							.accessibilityHidden(true)
					}
					.contentShape(.rect)
				}
				.accessibilityElement(children: .combine)
			}
			if let credit = environment.credit {
				Link("Recorded by \(credit.name)", destination: credit.url)
					.font(.footnote)
					.foregroundStyle(.secondary)
					.underline()
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}

/// An Environment: its picture, then its name, place and visionOS version.
struct EnvironmentShareCard: View {
	let environment: VisionEnvironment
	let system: String?

	var body: some View {
		ShowcaseShareCard(title: environment.name) {
			if let picture = ShareCardArtwork(asset: environment.preview)?.readyImage {
				Image(decorative: picture, scale: 1)
					.resizable()
					.scaledToFit()
					.clipShape(.rect(cornerRadius: 12, style: .continuous))
					.padding(24)
			}
		} lines: {
			if let place = environment.place { Text(place) }
			if let system { Text(system) }
			Text(environment.summary)
				.lineLimit(5)
				.padding(.top, 8)
		}
	}
}

#Preview("Phone width") {
	@Previewable @Environment(\.catalogue) var catalogue
	NavigationStack {
		if let environment = catalogue.environment("thorsmork") { EnvironmentView(environment: environment) }
	}
	.frame(width: 390, height: 760)
	.environment(Browser())
}

#Preview("Mac width") {
	@Previewable @Environment(\.catalogue) var catalogue
	NavigationStack {
		if let environment = catalogue.environment("bora-bora") { EnvironmentView(environment: environment) }
	}
	.frame(width: 1000, height: 760)
	.environment(Browser())
}

#Preview("Grid") {
	NavigationStack { EnvironmentsView() }
		.frame(width: 1000, height: 760)
		.environment(Browser())
}

#Preview("Share card") {
	@Previewable @Environment(\.catalogue) var catalogue
	if let environment = catalogue.environment("bora-bora") {
		EnvironmentShareCard(environment: environment, system: catalogue.system(environment.system)?.title)
	}
}
