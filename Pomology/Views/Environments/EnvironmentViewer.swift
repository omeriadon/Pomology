import SwiftUI

extension View {
	/// Opens an Environment over the whole screen, or in a sheet on the Mac.
	func environmentViewer(_ selected: Binding<VisionEnvironment?>) -> some View {
		#if os(iOS)
			fullScreenCover(item: selected) { environment in
				EnvironmentViewer(environment: environment)
					.hidesTabBar()
			}
		#else
			sheet(item: selected) { environment in
				EnvironmentViewer(environment: environment)
					.frame(minWidth: 720, idealWidth: 1100, minHeight: 480, idealHeight: 640)
			}
		#endif
	}
}

/// One Environment filling the screen, to look around when there's a panorama of it.
struct EnvironmentViewer: View {
	@Environment(\.dismiss) private var dismiss
	@Environment(\.catalogue) private var catalogue
	@Environment(\.colorScheme) private var colorScheme
	let environment: VisionEnvironment

	@State private var showsNight = false
	@State private var showsControls = true

	private var scene: VisionEnvironment.Scene? {
		showsNight ? environment.night ?? environment.day : environment.day ?? environment.night
	}

	var body: some View {
		ZStack {
			Color.black.ignoresSafeArea()

			Group {
				if let scene, let band = scene.band {
					LoadedPanorama(asset: scene.asset, band: band, name: environment.name)
						.id(scene.asset)
				} else {
					CatalogueImage(asset: scene?.asset ?? environment.preview, quality: .original) {
						ProgressView().tint(.white)
					}
					.accessibilityLabel(environment.name)
				}
			}
			.ignoresSafeArea()
			.onTapGesture {
				withAnimation(.easeInOut(duration: 0.2)) { showsControls.toggle() }
			}

			// Always there, so hiding runs the same fade as showing.
			VStack {
				topBar
				Spacer()
				caption
			}
			.padding(20)
			.opacity(showsControls ? 1 : 0)
			.allowsHitTesting(showsControls)
			.accessibilityHidden(!showsControls)
		}
		// White symbols and text on glass that stays dark, whatever the app's appearance.
		.environment(\.colorScheme, .dark)
		.onAppear {
			showsNight = environment.day == nil || (colorScheme == .dark && environment.night != nil)
		}
		#if os(iOS)
		.statusBarHidden(!showsControls)
		#endif
	}

	private var topBar: some View {
		HStack(spacing: 12) {
			Text(environment.name)
				.font(.headline)
				.padding(.horizontal, 16)
				.padding(.vertical, 10)
				.glassEffect(.clear, in: .capsule)

			Spacer()

			if environment.day != nil, environment.night != nil {
				Button {
					withAnimation(.easeInOut(duration: 0.2)) { showsNight.toggle() }
				} label: {
					Label(showsNight ? "Dark" : "Light", systemImage: showsNight ? "moon.fill" : "sun.max.fill")
						.font(.subheadline.weight(.medium))
						.padding(.horizontal, 12)
						.padding(.vertical, 8)
						.glassEffect(.clear.interactive(), in: .capsule)
				}
				.buttonStyle(.plain)
			}

			Button { dismiss() } label: {
				Image(systemName: "xmark")
					.font(.body.weight(.semibold))
					.frame(width: 36, height: 36)
					.glassEffect(.clear.interactive(), in: .circle)
			}
			.buttonStyle(.plain)
			.keyboardShortcut(.cancelAction)
			.accessibilityLabel("Close")
		}
		.foregroundStyle(.white)
	}

	private var caption: some View {
		VStack(alignment: .leading, spacing: 4) {
			Text([environment.place, catalogue.system(environment.system)?.title].compactMap(\.self).joined(separator: " · "))
				.font(.subheadline.weight(.semibold))
			Text(environment.summary)
				.font(.footnote)
				.fixedSize(horizontal: false, vertical: true)
			if let credit = scene?.credit {
				Link("Recorded by \(credit.name)", destination: credit.url)
					.font(.caption)
					.underline()
			}
		}
		.foregroundStyle(.white)
		.padding(16)
		.frame(maxWidth: 460, alignment: .leading)
		.glassEffect(.clear, in: .rect(cornerRadius: 20))
	}
}

/// Downloads a panorama the first time it's opened, then shows it.
private struct LoadedPanorama: View {
	let asset: String
	let band: PanoramaBand
	let name: String
	@State private var image: CGImage?
	@State private var hasFailed = false

	var body: some View {
		ZStack {
			if let image {
				PanoramaView(image: image, band: band, name: name)
					.transition(.opacity)
			} else if hasFailed {
				ContentUnavailableView("Couldn't Load This Environment", systemImage: "wifi.slash")
			} else {
				ProgressView()
					.tint(.white)
					.accessibilityLabel("Loading \(name)")
			}
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.task {
			let loaded = await CatalogueImages.image(for: CatalogueImages.Key(asset: asset, dark: false, quality: .original))
			guard !Task.isCancelled else { return }
			withAnimation(.easeOut(duration: 0.3)) {
				image = loaded
				hasFailed = loaded == nil
			}
		}
	}
}
